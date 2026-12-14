import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import 'party.dart';

/// Reads/writes customers and suppliers. The table name always comes from
/// [PartyKind], never from user input.
class PartyRepository {
  PartyRepository(this._db, this.kind);

  final AppDatabase _db;
  final PartyKind kind;

  String get _table => kind.table;
  String get _docTable => kind.isCustomer ? 'sales' : 'purchases';
  String get _dueColumn => 'due_minor';

  Future<List<Party>> search({String query = '', bool includeInactive = false}) async {
    final String trimmed = query.trim();
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT * FROM $_table
      WHERE (? = '' OR name LIKE ? OR IFNULL(phone, '') LIKE ?)
        ${includeInactive ? '' : 'AND is_active = 1'}
      ORDER BY name COLLATE NOCASE
      ''',
      variables: <Variable<Object>>[
        Variable<String>(trimmed),
        Variable<String>('%$trimmed%'),
        Variable<String>('%$trimmed%'),
      ],
    );
    return rows.map(Party.fromMap).toList(growable: false);
  }

  /// List with outstanding balances computed in SQL (no N+1 queries).
  Future<List<PartyWithBalance>> searchWithBalances({
    String query = '',
    bool includeInactive = false,
  }) async {
    final String trimmed = query.trim();
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT t.*,
        (t.opening_balance_minor
         + COALESCE((SELECT SUM($_dueColumn) FROM $_docTable d WHERE d.$_partyColumn = t.id), 0)
         - COALESCE((SELECT SUM(total_minor) FROM $_returnTable r WHERE r.$_partyColumn = t.id), 0)
         - COALESCE((SELECT SUM(amount_minor) FROM payments p
                     WHERE p.party_type = ? AND p.party_id = t.id
                       AND ${kind.isCustomer ? 'p.sale_id' : 'p.purchase_id'} IS NULL), 0)
        ) AS balance_minor
      FROM $_table t
      WHERE (? = '' OR t.name LIKE ? OR IFNULL(t.phone, '') LIKE ?)
        ${includeInactive ? '' : 'AND t.is_active = 1'}
      ORDER BY t.name COLLATE NOCASE
      ''',
      variables: <Variable<Object>>[
        Variable<String>(kind.partyType),
        Variable<String>(trimmed),
        Variable<String>('%$trimmed%'),
        Variable<String>('%$trimmed%'),
      ],
    );
    return rows
        .map(
          (Map<String, Object?> row) => PartyWithBalance(
            party: Party.fromMap(row),
            balanceMinor: row.intOf('balance_minor'),
          ),
        )
        .toList(growable: false);
  }

  Future<Party?> byId(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      'SELECT * FROM $_table WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    return row == null ? null : Party.fromMap(row);
  }

  Future<int> save(Party party) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (party.id == null) {
      final int id = await _db.insert(
        'INSERT INTO $_table (name, phone, email, address, note, '
        'opening_balance_minor, is_active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(party.name.trim()),
          Variable<String>(party.phone.trim()),
          Variable<String>(party.email.trim()),
          Variable<String>(party.address.trim()),
          Variable<String>(party.note.trim()),
          Variable<int>(party.openingBalanceMinor),
          Variable<int>(party.isActive ? 1 : 0),
          Variable<int>(now),
          Variable<int>(now),
        ],
      );
      await _db.log(
        entityType: kind.name,
        entityId: id,
        action: 'create',
        details: party.name,
      );
      return id;
    }
    await _db.write(
      'UPDATE $_table SET name = ?, phone = ?, email = ?, address = ?, note = ?, '
      'opening_balance_minor = ?, is_active = ?, updated_at = ? WHERE id = ?',
      variables: <Variable<Object>>[
        Variable<String>(party.name.trim()),
        Variable<String>(party.phone.trim()),
        Variable<String>(party.email.trim()),
        Variable<String>(party.address.trim()),
        Variable<String>(party.note.trim()),
        Variable<int>(party.openingBalanceMinor),
        Variable<int>(party.isActive ? 1 : 0),
        Variable<int>(now),
        Variable<int>(party.id!),
      ],
    );
    await _db.log(
      entityType: kind.name,
      entityId: party.id,
      action: 'update',
      details: party.name,
    );
    return party.id!;
  }

  /// Deletes a party. Refused when any invoice/bill references it, so history is
  /// never silently orphaned.
  Future<void> delete(int id) async {
    final int references = await _db.scalarInt(
      'SELECT COUNT(*) AS value FROM $_docTable WHERE '
      '${kind.isCustomer ? 'customer_id' : 'supplier_id'} = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
      column: 'value',
    );
    if (references > 0) {
      throw const AppException(ErrorCodes.hasTransactions);
    }
    await _db.write(
      'DELETE FROM $_table WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    await _db.log(entityType: kind.name, entityId: id, action: 'delete');
  }

  /// Outstanding balance.
  ///
  /// customer: opening + Σ invoice dues − Σ returns − Σ unallocated payments
  /// supplier: opening + Σ bill dues  − Σ returns − Σ unallocated payments
  /// Payments allocated to an invoice are already reflected in `paid_minor`, so
  /// they are excluded here to avoid double counting.
  Future<int> outstanding(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      '''
      SELECT
        (SELECT opening_balance_minor FROM $_table WHERE id = ?) +
        (SELECT COALESCE(SUM($_dueColumn), 0) FROM $_docTable WHERE $_partyColumn = ?) -
        (SELECT COALESCE(SUM(total_minor), 0) FROM $_returnTable WHERE $_partyColumn = ?) -
        (SELECT COALESCE(SUM(amount_minor), 0) FROM payments
           WHERE party_type = ? AND party_id = ? AND ${kind.isCustomer ? 'sale_id' : 'purchase_id'} IS NULL)
      AS value
      ''',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<String>(kind.partyType),
        Variable<int>(id),
      ],
    );
    return row?.intOf('value') ?? 0;
  }

  String get _partyColumn => kind.isCustomer ? 'customer_id' : 'supplier_id';

  String get _returnTable =>
      kind.isCustomer ? 'sales_returns' : 'purchase_returns';

  Future<PartySummary> summary(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      '''
      SELECT
        (SELECT COUNT(*) FROM $_docTable WHERE $_partyColumn = ?) AS invoice_count,
        (SELECT COALESCE(SUM(total_minor), 0) FROM $_docTable WHERE $_partyColumn = ?) AS total_minor,
        (SELECT COALESCE(SUM(paid_minor), 0) FROM $_docTable WHERE $_partyColumn = ?) AS paid_minor,
        (SELECT MAX(occurred_at) FROM $_docTable WHERE $_partyColumn = ?) AS last_at
      ''',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
      ],
    );
    final int outstandingMinor = await outstanding(id);
    return PartySummary(
      invoiceCount: row?.intOf('invoice_count') ?? 0,
      totalBusinessMinor: row?.intOf('total_minor') ?? 0,
      outstandingMinor: outstandingMinor,
      paidMinor: row?.intOf('paid_minor') ?? 0,
      lastActivity: row?['last_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row!.intOf('last_at')),
    );
  }

  /// Invoices/bills for the party, newest first.
  Future<List<Map<String, Object?>>> documents(int id, {int limit = 50}) {
    return _db.selectRows(
      '''
      SELECT * FROM $_docTable WHERE $_partyColumn = ?
      ORDER BY occurred_at DESC, id DESC LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(limit),
      ],
    );
  }

  /// Payments recorded for the party, newest first.
  Future<List<Map<String, Object?>>> payments(int id, {int limit = 50}) {
    return _db.selectRows(
      '''
      SELECT p.*, a.name AS account_name
      FROM payments p
      LEFT JOIN accounts a ON a.id = p.account_id
      WHERE p.party_type = ? AND p.party_id = ?
      ORDER BY p.occurred_at DESC, p.id DESC LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<String>(kind.partyType),
        Variable<int>(id),
        Variable<int>(limit),
      ],
    );
  }

  /// Statement lines: opening balance, every invoice/bill, every payment and
  /// every return, in chronological order.
  Future<List<StatementEntry>> statement(Party party) async {
    final List<Map<String, Object?>> docs = await _db.selectRows(
      'SELECT * FROM $_docTable WHERE $_partyColumn = ? ORDER BY occurred_at',
      variables: <Variable<Object>>[Variable<int>(party.id ?? 0)],
    );
    final List<Map<String, Object?>> pays = await _db.selectRows(
      'SELECT * FROM payments WHERE party_type = ? AND party_id = ? ORDER BY occurred_at',
      variables: <Variable<Object>>[
        Variable<String>(kind.partyType),
        Variable<int>(party.id ?? 0),
      ],
    );
    final List<Map<String, Object?>> returns = await _db.selectRows(
      'SELECT * FROM $_returnTable WHERE $_partyColumn = ? ORDER BY occurred_at',
      variables: <Variable<Object>>[Variable<int>(party.id ?? 0)],
    );

    final List<StatementEntry> entries = <StatementEntry>[];
    if (party.openingBalanceMinor != 0) {
      entries.add(
        StatementEntry(
          date: party.createdAt ?? DateTime.now(),
          description: 'Opening balance',
          debitMinor: kind.isCustomer ? party.openingBalanceMinor : 0,
          creditMinor: kind.isCustomer ? 0 : party.openingBalanceMinor,
        ),
      );
    }
    for (final Map<String, Object?> doc in docs) {
      entries.add(
        StatementEntry(
          date: DateTime.fromMillisecondsSinceEpoch(doc.intOf('occurred_at')),
          description: kind.isCustomer
              ? 'Invoice ${doc.stringOf('invoice_no')}'
              : 'Bill ${doc.stringOf('bill_no')}',
          reference: kind.isCustomer
              ? doc.stringOf('invoice_no')
              : doc.stringOf('bill_no'),
          debitMinor: doc.intOf('total_minor'),
        ),
      );
    }
    for (final Map<String, Object?> payment in pays) {
      entries.add(
        StatementEntry(
          date: DateTime.fromMillisecondsSinceEpoch(payment.intOf('occurred_at')),
          description: kind.isCustomer ? 'Payment received' : 'Payment made',
          creditMinor: payment.intOf('amount_minor'),
        ),
      );
    }
    for (final Map<String, Object?> ret in returns) {
      entries.add(
        StatementEntry(
          date: DateTime.fromMillisecondsSinceEpoch(ret.intOf('occurred_at')),
          description: kind.isCustomer ? 'Sales return' : 'Purchase return',
          creditMinor: ret.intOf('total_minor'),
        ),
      );
    }
    entries.sort((StatementEntry a, StatementEntry b) => a.date.compareTo(b.date));
    return entries;
  }
}
