import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import 'account.dart';

/// Account balances are derived, never stored:
///
/// ```
/// balance = opening
///         + customer payments           (money in)
///         + purchase returns            (refunds received)
///         + transfers in
///         - supplier payments           (money out)
///         - expenses
///         - sales returns               (refunds paid)
///         - transfers out
/// ```
class AccountRepository {
  AccountRepository(this._db);

  final AppDatabase _db;

  static const String _balanceExpression = '''
    a.opening_balance_minor
    + COALESCE((SELECT SUM(amount_minor) FROM payments p WHERE p.account_id = a.id AND p.party_type = 'customer'), 0)
    + COALESCE((SELECT SUM(total_minor) FROM purchase_returns r WHERE r.account_id = a.id), 0)
    + COALESCE((SELECT SUM(amount_minor) FROM account_transfers t WHERE t.to_account_id = a.id), 0)
    - COALESCE((SELECT SUM(amount_minor) FROM payments p WHERE p.account_id = a.id AND p.party_type = 'supplier'), 0)
    - COALESCE((SELECT SUM(amount_minor) FROM expenses e WHERE e.account_id = a.id), 0)
    - COALESCE((SELECT SUM(total_minor) FROM sales_returns r WHERE r.account_id = a.id), 0)
    - COALESCE((SELECT SUM(amount_minor) FROM account_transfers t WHERE t.from_account_id = a.id), 0)
  ''';

  Future<List<Account>> all({bool includeInactive = false}) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT a.*, ($_balanceExpression) AS balance_minor
      FROM accounts a
      ${includeInactive ? '' : 'WHERE a.is_active = 1'}
      ORDER BY a.type, a.name COLLATE NOCASE
      ''',
    );
    return rows.map(Account.fromMap).toList(growable: false);
  }

  Future<Account?> byId(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      'SELECT a.*, ($_balanceExpression) AS balance_minor FROM accounts a WHERE a.id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    return row == null ? null : Account.fromMap(row);
  }

  /// First active account, used as the default payment account.
  Future<Account?> defaultAccount() async {
    final List<Account> accounts = await all();
    if (accounts.isEmpty) return null;
    return accounts.first;
  }

  Future<int> save(Account account) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (account.id == null) {
      final int id = await _db.insert(
        'INSERT INTO accounts (name, type, account_number, opening_balance_minor, '
        'note, is_active, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(account.name.trim()),
          Variable<String>(account.type.name),
          Variable<String>(account.accountNumber.trim()),
          Variable<int>(account.openingBalanceMinor),
          Variable<String>(account.note.trim()),
          Variable<int>(account.isActive ? 1 : 0),
          Variable<int>(now),
        ],
      );
      await _db.log(
        entityType: 'account',
        entityId: id,
        action: 'create',
        details: account.name,
      );
      return id;
    }
    await _db.write(
      'UPDATE accounts SET name = ?, type = ?, account_number = ?, '
      'opening_balance_minor = ?, note = ?, is_active = ? WHERE id = ?',
      variables: <Variable<Object>>[
        Variable<String>(account.name.trim()),
        Variable<String>(account.type.name),
        Variable<String>(account.accountNumber.trim()),
        Variable<int>(account.openingBalanceMinor),
        Variable<String>(account.note.trim()),
        Variable<int>(account.isActive ? 1 : 0),
        Variable<int>(account.id!),
      ],
    );
    await _db.log(
      entityType: 'account',
      entityId: account.id,
      action: 'update',
      details: account.name,
    );
    return account.id!;
  }

  Future<void> delete(int id) async {
    final int used = await _db.scalarInt(
      'SELECT (SELECT COUNT(*) FROM payments WHERE account_id = ?) + '
      '(SELECT COUNT(*) FROM expenses WHERE account_id = ?) + '
      '(SELECT COUNT(*) FROM account_transfers WHERE from_account_id = ? OR to_account_id = ?) '
      'AS value',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
      ],
    );
    if (used > 0) throw const AppException(ErrorCodes.hasTransactions);
    await _db.write(
      'DELETE FROM accounts WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    await _db.log(entityType: 'account', entityId: id, action: 'delete');
  }

  /// Atomically moves money between two accounts.
  Future<void> transfer({
    required int fromId,
    required int toId,
    required int amountMinor,
    required DateTime date,
    String note = '',
  }) async {
    if (fromId == toId) throw const AppException(ErrorCodes.sameAccount);
    if (amountMinor <= 0) throw const AppException(ErrorCodes.positive);
    final Account? from = await byId(fromId);
    if (from == null) throw const AppException(ErrorCodes.notFound);
    if (from.balanceMinor < amountMinor) {
      throw const AppException(ErrorCodes.insufficientFunds);
    }
    await _db.transaction(() async {
      await _db.insert(
        'INSERT INTO account_transfers (from_account_id, to_account_id, '
        'amount_minor, occurred_at, note, created_at) VALUES (?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<int>(fromId),
          Variable<int>(toId),
          Variable<int>(amountMinor),
          Variable<int>(date.millisecondsSinceEpoch),
          Variable<String>(note.trim()),
          Variable<int>(DateTime.now().millisecondsSinceEpoch),
        ],
      );
      await _db.log(
        entityType: 'transfer',
        action: 'create',
        details: '$amountMinor minor units',
      );
    });
  }

  /// Combined ledger for one account, newest first.
  Future<List<AccountEntry>> ledger(int id, {int limit = 200}) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT occurred_at, amount_minor, 'customer' AS kind, IFNULL(note, '') AS note,
             IFNULL(reference, '') AS reference, 'Customer payment' AS label
      FROM payments WHERE account_id = ? AND party_type = 'customer'
      UNION ALL
      SELECT occurred_at, amount_minor, 'supplier', IFNULL(note, ''), IFNULL(reference, ''), 'Supplier payment'
      FROM payments WHERE account_id = ? AND party_type = 'supplier'
      UNION ALL
      SELECT occurred_at, amount_minor, 'expense', IFNULL(note, ''), '', 'Expense'
      FROM expenses WHERE account_id = ?
      UNION ALL
      SELECT occurred_at, amount_minor, 'transfer_in', IFNULL(note, ''), '', 'Transfer in'
      FROM account_transfers WHERE to_account_id = ?
      UNION ALL
      SELECT occurred_at, amount_minor, 'transfer_out', IFNULL(note, ''), '', 'Transfer out'
      FROM account_transfers WHERE from_account_id = ?
      UNION ALL
      SELECT occurred_at, total_minor, 'sale_return', IFNULL(note, ''), '', 'Sales return'
      FROM sales_returns WHERE account_id = ?
      UNION ALL
      SELECT occurred_at, total_minor, 'purchase_return', IFNULL(note, ''), '', 'Purchase return'
      FROM purchase_returns WHERE account_id = ?
      ORDER BY occurred_at DESC LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(id),
        Variable<int>(limit),
      ],
    );
    return rows.map((Map<String, Object?> row) {
      final String kind = row.stringOf('kind');
      final bool inflow = kind == 'customer' ||
          kind == 'transfer_in' ||
          kind == 'purchase_return';
      final String label = row.stringOf('label');
      final String note = row.stringOf('note');
      return AccountEntry(
        date: DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
        description: note.isEmpty ? label : '$label · $note',
        amountMinor: row.intOf('amount_minor'),
        isInflow: inflow,
      );
    }).toList(growable: false);
  }

  Future<int> totalByType(AccountType type) async {
    final List<Account> accounts = await all();
    return accounts
        .where((Account a) => a.type == type)
        .fold<int>(0, (int sum, Account a) => sum + a.balanceMinor);
  }
}
