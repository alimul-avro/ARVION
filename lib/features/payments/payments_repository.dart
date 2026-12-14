import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/finance/invoice_calculator.dart';
import '../../core/utils/formatters.dart';
import 'payment.dart';

/// Money received from customers and paid to suppliers.
///
/// Payments allocated to an invoice/bill keep that document's `paid_minor` in
/// sync; deleting such a payment rewinds the document. Payments without a
/// document are on-account (advance) payments and affect the party balance
/// directly.
class PaymentsRepository {
  PaymentsRepository(this._db);

  final AppDatabase _db;

  Future<List<PaymentRecord>> list({
    DateTime? from,
    DateTime? to,
    String partyType = '',
    String query = '',
    int limit = 500,
  }) async {
    final int fromMs = (from ?? DateTime(2000)).millisecondsSinceEpoch;
    final int toMs = (to ?? DateTime(2100)).millisecondsSinceEpoch;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.*, a.name AS account_name,
        COALESCE(
          NULLIF((SELECT name FROM customers c WHERE p.party_type = 'customer' AND c.id = p.party_id), ''),
          NULLIF((SELECT name FROM suppliers s WHERE p.party_type = 'supplier' AND s.id = p.party_id), '')
        ) AS party_name
      FROM payments p
      LEFT JOIN accounts a ON a.id = p.account_id
      WHERE p.occurred_at BETWEEN ? AND ?
        AND (? = '' OR p.party_type = ?)
        AND (? = '' OR IFNULL(p.reference, '') LIKE ? OR IFNULL(p.note, '') LIKE ?)
      ORDER BY p.occurred_at DESC, p.id DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
        Variable<String>(partyType),
        Variable<String>(partyType),
        Variable<String>(query.trim()),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
        Variable<int>(limit),
      ],
    );
    return rows.map(PaymentRecord.fromMap).toList(growable: false);
  }

  /// On-account payment that is not tied to a single invoice.
  Future<int> record({
    required String partyType,
    required int partyId,
    required int accountId,
    required int amountMinor,
    DateTime? date,
    String method = 'cash',
    String reference = '',
    String note = '',
  }) async {
    if (amountMinor <= 0) throw const AppException(ErrorCodes.positive);
    final int now = DateTime.now().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final int id = await _db.insert(
        'INSERT INTO payments (party_type, party_id, account_id, amount_minor, '
        'occurred_at, method, reference, note, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(partyType),
          Variable<int>(partyId),
          Variable<int>(accountId),
          Variable<int>(amountMinor),
          Variable<int>((date ?? DateTime.now()).millisecondsSinceEpoch),
          Variable<String>(method),
          Variable<String>(reference),
          Variable<String>(note),
          Variable<int>(now),
        ],
      );
      await _db.log(
        entityType: 'payment',
        entityId: id,
        action: 'create',
        details: '$partyType $partyId · $amountMinor',
      );
      return id;
    });
  }

  Future<void> delete(int id) async {
    await _db.transaction(() async {
      final Map<String, Object?>? payment = await _db.selectOne(
        'SELECT * FROM payments WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(id)],
      );
      if (payment == null) return;
      final int? saleId = payment.intOrNull('sale_id');
      final int? purchaseId = payment.intOrNull('purchase_id');
      final int amount = payment.intOf('amount_minor');

      if (saleId != null) {
        final Map<String, Object?>? sale = await _db.selectOne(
          'SELECT total_minor, paid_minor FROM sales WHERE id = ?',
          variables: <Variable<Object>>[Variable<int>(saleId)],
        );
        if (sale != null) {
          final int total = sale.intOf('total_minor');
          final int paid = (sale.intOf('paid_minor') - amount).clamp(0, total);
          await _db.write(
            'UPDATE sales SET paid_minor = ?, due_minor = ?, status = ?, updated_at = ? WHERE id = ?',
            variables: <Variable<Object>>[
              Variable<int>(paid),
              Variable<int>(total - paid),
              Variable<String>(InvoiceCalculator.statusFor(total, paid)),
              Variable<int>(DateTime.now().millisecondsSinceEpoch),
              Variable<int>(saleId),
            ],
          );
        }
      }
      if (purchaseId != null) {
        final Map<String, Object?>? purchase = await _db.selectOne(
          'SELECT total_minor, paid_minor FROM purchases WHERE id = ?',
          variables: <Variable<Object>>[Variable<int>(purchaseId)],
        );
        if (purchase != null) {
          final int total = purchase.intOf('total_minor');
          final int paid =
              (purchase.intOf('paid_minor') - amount).clamp(0, total);
          await _db.write(
            'UPDATE purchases SET paid_minor = ?, due_minor = ?, status = ?, updated_at = ? WHERE id = ?',
            variables: <Variable<Object>>[
              Variable<int>(paid),
              Variable<int>(total - paid),
              Variable<String>(InvoiceCalculator.statusFor(total, paid)),
              Variable<int>(DateTime.now().millisecondsSinceEpoch),
              Variable<int>(purchaseId),
            ],
          );
        }
      }

      await _db.write(
        'DELETE FROM payments WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(id)],
      );
      await _db.log(entityType: 'payment', entityId: id, action: 'delete');
    });
  }

  Future<int> totalIn(DateTime from, DateTime to) async {
    return _db.scalarInt(
      'SELECT COALESCE(SUM(amount_minor), 0) AS value FROM payments '
      "WHERE party_type = 'customer' AND occurred_at BETWEEN ? AND ?",
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
  }

  Future<int> totalOut(DateTime from, DateTime to) async {
    return _db.scalarInt(
      'SELECT COALESCE(SUM(amount_minor), 0) AS value FROM payments '
      "WHERE party_type = 'supplier' AND occurred_at BETWEEN ? AND ?",
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
  }
}
