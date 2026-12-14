import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/finance/invoice_calculator.dart';
import '../../core/services/profile_repository.dart';
import '../../core/utils/formatters.dart';
import '../accounts/account_repository.dart';
import 'purchase.dart';

/// Purchase workflow: supplier bills increase stock, payments reduce the
/// payable, returns send stock back.
class PurchasesRepository {
  PurchasesRepository(this._db, this._sequences, this._accounts);

  final AppDatabase _db;
  final ProfileRepository _sequences;
  final AccountRepository _accounts;

  static const String _selectPurchase = '''
    SELECT p.*, s.name AS supplier_name
    FROM purchases p
    LEFT JOIN suppliers s ON s.id = p.supplier_id
  ''';

  Future<List<Purchase>> list({
    DateTime? from,
    DateTime? to,
    int? supplierId,
    String query = '',
    int limit = 500,
  }) async {
    final int fromMs = (from ?? DateTime(2000)).millisecondsSinceEpoch;
    final int toMs = (to ?? DateTime(2100)).millisecondsSinceEpoch;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      $_selectPurchase
      WHERE p.occurred_at BETWEEN ? AND ?
        AND (? IS NULL OR p.supplier_id = ?)
        AND (? = '' OR p.bill_no LIKE ? OR IFNULL(s.name, '') LIKE ?)
      ORDER BY p.occurred_at DESC, p.id DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
        Variable<int>(supplierId),
        Variable<int>(supplierId),
        Variable<String>(query.trim()),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
        Variable<int>(limit),
      ],
    );
    return rows.map(Purchase.fromMap).toList(growable: false);
  }

  Future<Purchase?> byId(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      '$_selectPurchase WHERE p.id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    if (row == null) return null;
    final List<Map<String, Object?>> items = await _db.selectRows(
      'SELECT * FROM purchase_items WHERE purchase_id = ? ORDER BY id',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    return Purchase.fromMap(row).copyWith(
      items: items.map(PurchaseItem.fromMap).toList(growable: false),
    );
  }

  Future<int> create(PurchaseDraft draft) async {
    if (draft.lines.isEmpty) throw const AppException(ErrorCodes.required);
    final InvoiceTotals totals = InvoiceCalculator.document(
      lines: draft.lines
          .map(
            (PurchaseLineDraft line) => InvoiceLineInput(
              quantity: line.quantity,
              unitPriceMinor: line.unitPriceMinor,
              discountMinor: line.discountMinor,
              taxRateBps: line.taxRateBps,
            ),
          )
          .toList(growable: false),
      documentDiscountMinor: draft.discountMinor,
    );
    if (draft.paidMinor < 0 || draft.paidMinor > totals.totalMinor) {
      throw const AppException(ErrorCodes.amount);
    }

    final int now = DateTime.now().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final String billNo = await _sequences.nextNumber('purchase');
      final int purchaseId = await _db.insert(
        '''
        INSERT INTO purchases (bill_no, supplier_id, occurred_at, subtotal_minor,
          discount_minor, tax_minor, total_minor, paid_minor, due_minor, status,
          note, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: <Variable<Object>>[
          Variable<String>(billNo),
          Variable<int>(draft.supplierId),
          Variable<int>(draft.date.millisecondsSinceEpoch),
          Variable<int>(totals.subtotalMinor),
          Variable<int>(totals.lineDiscountMinor + totals.documentDiscountMinor),
          Variable<int>(totals.taxMinor),
          Variable<int>(totals.totalMinor),
          Variable<int>(draft.paidMinor),
          Variable<int>(totals.totalMinor - draft.paidMinor),
          Variable<String>(
            InvoiceCalculator.statusFor(totals.totalMinor, draft.paidMinor),
          ),
          Variable<String>(draft.note.trim()),
          Variable<int>(now),
          Variable<int>(now),
        ],
      );

      for (int i = 0; i < draft.lines.length; i++) {
        final PurchaseLineDraft line = draft.lines[i];
        final InvoiceLineResult result = totals.lines[i];
        await _db.insert(
          '''
          INSERT INTO purchase_items (purchase_id, product_id, description,
            quantity, unit_price_minor, discount_minor, tax_rate_bps,
            line_total_minor)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: <Variable<Object>>[
            Variable<int>(purchaseId),
            Variable<int>(line.productId),
            Variable<String>(
              line.description.trim().isEmpty ? 'Item' : line.description.trim(),
            ),
            Variable<double>(line.quantity),
            Variable<int>(line.unitPriceMinor),
            Variable<int>(line.discountMinor),
            Variable<int>(line.taxRateBps),
            Variable<int>(result.totalMinor),
          ],
        );

        if (line.productId != null) {
          final Map<String, Object?>? product = await _db.selectOne(
            'SELECT is_service FROM products WHERE id = ?',
            variables: <Variable<Object>>[Variable<int>(line.productId!)],
          );
          final bool isService = (product?.intOf('is_service') ?? 1) == 1;
          if (!isService) {
            await _db.insert(
              'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
              'movement_type, reference_type, reference_id, note, occurred_at, created_at) '
              "VALUES (?, ?, ?, 'purchase', 'purchase', ?, ?, ?, ?)",
              variables: <Variable<Object>>[
                Variable<int>(line.productId!),
                Variable<double>(line.quantity),
                Variable<int>(line.unitPriceMinor),
                Variable<int>(purchaseId),
                Variable<String>(billNo),
                Variable<int>(draft.date.millisecondsSinceEpoch),
                Variable<int>(now),
              ],
            );
          }
          // Keep the product's purchase price in step with the latest bill.
          await _db.write(
            'UPDATE products SET purchase_price_minor = ?, updated_at = ? WHERE id = ?',
            variables: <Variable<Object>>[
              Variable<int>(line.unitPriceMinor),
              Variable<int>(now),
              Variable<int>(line.productId!),
            ],
          );
        }
      }

      if (draft.paidMinor > 0) {
        final int accountId = draft.accountId ??
            (await _accounts.defaultAccount())?.id ??
            (throw const AppException('accountRequired'));
        await _db.insert(
          'INSERT INTO payments (party_type, party_id, purchase_id, account_id, '
          'amount_minor, occurred_at, method, reference, note, created_at) '
          "VALUES ('supplier', ?, ?, ?, ?, ?, 'cash', ?, 'Bill payment', ?)",
          variables: <Variable<Object>>[
            Variable<int>(draft.supplierId ?? 0),
            Variable<int>(purchaseId),
            Variable<int>(accountId),
            Variable<int>(draft.paidMinor),
            Variable<int>(draft.date.millisecondsSinceEpoch),
            Variable<String>(billNo),
            Variable<int>(now),
          ],
        );
      }

      await _db.log(
        entityType: 'purchase',
        entityId: purchaseId,
        action: 'create',
        details: '$billNo · ${totals.totalMinor}',
      );
      return purchaseId;
    });
  }

  Future<void> addPayment({
    required int purchaseId,
    required int amountMinor,
    required int accountId,
    DateTime? date,
    String method = 'cash',
    String note = '',
  }) async {
    if (amountMinor <= 0) throw const AppException(ErrorCodes.positive);
    final int now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final Map<String, Object?>? purchase = await _db.selectOne(
        'SELECT total_minor, paid_minor, supplier_id, bill_no FROM purchases WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      if (purchase == null) throw const AppException(ErrorCodes.notFound);
      final int total = purchase.intOf('total_minor');
      final int paid = purchase.intOf('paid_minor');
      if (amountMinor > total - paid) {
        throw const AppException(ErrorCodes.amount);
      }
      final int newPaid = paid + amountMinor;
      await _db.insert(
        'INSERT INTO payments (party_type, party_id, purchase_id, account_id, '
        'amount_minor, occurred_at, method, reference, note, created_at) '
        "VALUES ('supplier', ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        variables: <Variable<Object>>[
          Variable<int>(purchase.intOf('supplier_id')),
          Variable<int>(purchaseId),
          Variable<int>(accountId),
          Variable<int>(amountMinor),
          Variable<int>((date ?? DateTime.now()).millisecondsSinceEpoch),
          Variable<String>(method),
          Variable<String>(purchase.stringOf('bill_no')),
          Variable<String>(note),
          Variable<int>(now),
        ],
      );
      await _db.write(
        'UPDATE purchases SET paid_minor = ?, due_minor = ?, status = ?, updated_at = ? WHERE id = ?',
        variables: <Variable<Object>>[
          Variable<int>(newPaid),
          Variable<int>(total - newPaid),
          Variable<String>(InvoiceCalculator.statusFor(total, newPaid)),
          Variable<int>(now),
          Variable<int>(purchaseId),
        ],
      );
      await _db.log(
        entityType: 'purchase',
        entityId: purchaseId,
        action: 'payment',
        details: '$amountMinor',
      );
    });
  }

  /// Purchase return: stock goes back to the supplier. When an account is
  /// given, the supplier refunds that amount into it.
  Future<int> createReturn({
    required int purchaseId,
    required Map<int, double> quantitiesByItemId,
    int? accountId,
    DateTime? date,
    String note = '',
  }) async {
    final Map<int, double> quantities = <int, double>{
      for (final MapEntry<int, double> entry in quantitiesByItemId.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    if (quantities.isEmpty) throw const AppException(ErrorCodes.required);
    final int now = DateTime.now().millisecondsSinceEpoch;
    final DateTime when = date ?? DateTime.now();

    return _db.transaction(() async {
      final Map<String, Object?>? purchase = await _db.selectOne(
        'SELECT id, bill_no, supplier_id FROM purchases WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      if (purchase == null) throw const AppException(ErrorCodes.notFound);
      final List<Map<String, Object?>> items = await _db.selectRows(
        'SELECT * FROM purchase_items WHERE purchase_id = ?',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );

      int total = 0;
      final List<Map<String, Object?>> selected = <Map<String, Object?>>[];
      for (final Map<String, Object?> item in items) {
        final double? qty = quantities[item.intOf('id')];
        if (qty == null) continue;
        if (qty > item.doubleOf('quantity')) {
          throw const AppException(ErrorCodes.quantity);
        }
        final int lineTotal = (qty * item.intOf('unit_price_minor')).round();
        total += lineTotal;
        selected.add(<String, Object?>{
          ...item,
          'return_qty': qty,
          'line_total': lineTotal,
        });
      }
      if (selected.isEmpty) throw const AppException(ErrorCodes.required);

      final String returnNo = await _sequences.nextNumber('purchase_return');
      final int returnId = await _db.insert(
        'INSERT INTO purchase_returns (return_no, purchase_id, supplier_id, '
        'account_id, occurred_at, total_minor, note, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(returnNo),
          Variable<int>(purchaseId),
          Variable<int>(purchase.intOrNull('supplier_id')),
          Variable<int>(accountId),
          Variable<int>(when.millisecondsSinceEpoch),
          Variable<int>(total),
          Variable<String>(note.trim()),
          Variable<int>(now),
        ],
      );

      for (final Map<String, Object?> item in selected) {
        final double qty = item.doubleOf('return_qty');
        await _db.insert(
          'INSERT INTO purchase_return_items (return_id, product_id, description, '
          'quantity, unit_price_minor, line_total_minor) VALUES (?, ?, ?, ?, ?, ?)',
          variables: <Variable<Object>>[
            Variable<int>(returnId),
            Variable<int>(item.intOrNull('product_id')),
            Variable<String>(item.stringOf('description')),
            Variable<double>(qty),
            Variable<int>(item.intOf('unit_price_minor')),
            Variable<int>(item.intOf('line_total')),
          ],
        );
        final int? productId = item.intOrNull('product_id');
        if (productId != null) {
          await _db.insert(
            'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
            'movement_type, reference_type, reference_id, note, occurred_at, created_at) '
            "VALUES (?, ?, ?, 'purchase_return', 'purchase_return', ?, ?, ?, ?)",
            variables: <Variable<Object>>[
              Variable<int>(productId),
              Variable<double>(-qty),
              Variable<int>(item.intOf('unit_price_minor')),
              Variable<int>(returnId),
              Variable<String>(returnNo),
              Variable<int>(when.millisecondsSinceEpoch),
              Variable<int>(now),
            ],
          );
        }
      }

      await _db.log(
        entityType: 'purchase_return',
        entityId: returnId,
        action: 'create',
        details: '$returnNo · $total',
      );
      return returnId;
    });
  }

  Future<void> delete(int purchaseId) async {
    await _db.transaction(() async {
      await _db.write(
        "DELETE FROM stock_movements WHERE reference_type = 'purchase' AND reference_id = ?",
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      await _db.write(
        "DELETE FROM stock_movements WHERE reference_type = 'purchase_return' AND "
        'reference_id IN (SELECT id FROM purchase_returns WHERE purchase_id = ?)',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      await _db.write(
        'DELETE FROM payments WHERE purchase_id = ?',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      await _db.write(
        'DELETE FROM purchases WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(purchaseId)],
      );
      await _db.log(
        entityType: 'purchase',
        entityId: purchaseId,
        action: 'delete',
      );
    });
  }

  Future<List<MapEntry<DateTime, int>>> dailyTotals({
    required DateTime from,
    required DateTime to,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      'SELECT occurred_at, total_minor FROM purchases WHERE occurred_at BETWEEN ? AND ?',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final Map<DateTime, int> buckets = <DateTime, int>{};
    for (final Map<String, Object?> row in rows) {
      final DateTime day = DateFormats.startOfDay(
        DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
      );
      buckets[day] = (buckets[day] ?? 0) + row.intOf('total_minor');
    }
    final List<DateTime> keys = buckets.keys.toList()..sort();
    return keys
        .map((DateTime key) => MapEntry<DateTime, int>(key, buckets[key]!))
        .toList(growable: false);
  }
}
