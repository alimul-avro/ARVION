import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/finance/invoice_calculator.dart';
import '../../core/services/profile_repository.dart';
import '../../core/utils/formatters.dart';
import '../accounts/account_repository.dart';
import 'sale.dart';

/// Sales workflow: create invoices, take payments, record returns.
///
/// Every multi-table write happens inside one SQLite transaction so a failure
/// can never leave a half-posted invoice or a stock ledger that disagrees with
/// the sales table.
class SalesRepository {
  SalesRepository(this._db, this._sequences, this._accounts);

  final AppDatabase _db;
  final ProfileRepository _sequences;
  final AccountRepository _accounts;

  static const String _selectSale = '''
    SELECT s.*, c.name AS customer_name
    FROM sales s
    LEFT JOIN customers c ON c.id = s.customer_id
  ''';

  Future<List<Sale>> list({
    DateTime? from,
    DateTime? to,
    int? customerId,
    String query = '',
    int limit = 500,
  }) async {
    final int fromMs = (from ?? DateTime(2000)).millisecondsSinceEpoch;
    final int toMs = (to ?? DateTime(2100)).millisecondsSinceEpoch;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      $_selectSale
      WHERE s.occurred_at BETWEEN ? AND ?
        AND (? IS NULL OR s.customer_id = ?)
        AND (? = '' OR s.invoice_no LIKE ? OR IFNULL(c.name, '') LIKE ?)
      ORDER BY s.occurred_at DESC, s.id DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
        Variable<int>(customerId),
        Variable<int>(customerId),
        Variable<String>(query.trim()),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
        Variable<int>(limit),
      ],
    );
    return rows.map(Sale.fromMap).toList(growable: false);
  }

  Future<Sale?> byId(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      '$_selectSale WHERE s.id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    if (row == null) return null;
    final List<Map<String, Object?>> items = await _db.selectRows(
      'SELECT * FROM sale_items WHERE sale_id = ? ORDER BY id',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    return Sale.fromMap(row).copyWith(
      items: items.map(SaleItem.fromMap).toList(growable: false),
    );
  }

  /// Validates stock for every line (services are ignored), inside a
  /// transaction, and throws [ErrorCodes.insufficientStock] when short.
  Future<void> _validateStock(List<SaleLineDraft> lines) async {
    for (final SaleLineDraft line in lines) {
      if (line.productId == null || line.quantity <= 0) continue;
      final Map<String, Object?>? product = await _db.selectOne(
        'SELECT is_service, name FROM products WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(line.productId!)],
      );
      if (product == null) continue;
      if (product.intOf('is_service') == 1) continue;
      final double available = await _db
          .selectOne(
            'SELECT COALESCE(SUM(quantity), 0) AS value FROM stock_movements WHERE product_id = ?',
            variables: <Variable<Object>>[Variable<int>(line.productId!)],
          )
          .then((Map<String, Object?>? row) => row?.doubleOf('value') ?? 0);
      if (available < line.quantity) {
        throw AppException(
          ErrorCodes.insufficientStock,
          details: '${product.stringOf('name')}: $available',
        );
      }
    }
  }

  /// Creates an invoice with its items, stock movements and optional payment.
  Future<int> create(SaleDraft draft) async {
    if (draft.lines.isEmpty) throw const AppException(ErrorCodes.required);
    if (draft.paidMinor < 0) throw const AppException(ErrorCodes.amount);

    final InvoiceTotals totals = InvoiceCalculator.document(
      lines: draft.lines
          .map(
            (SaleLineDraft line) => InvoiceLineInput(
              quantity: line.quantity,
              unitPriceMinor: line.unitPriceMinor,
              discountMinor: line.discountMinor,
              taxRateBps: line.taxRateBps,
              unitCostMinor: line.unitCostMinor,
            ),
          )
          .toList(growable: false),
      documentDiscountMinor: draft.discountMinor,
    );
    if (draft.paidMinor > totals.totalMinor) {
      throw const AppException(ErrorCodes.amount);
    }

    final int now = DateTime.now().millisecondsSinceEpoch;
    return _db.transaction(() async {
      await _validateStock(draft.lines);
      final String invoiceNo = await _sequences.nextNumber('invoice');
      final String status = InvoiceCalculator.statusFor(
        totals.totalMinor,
        draft.paidMinor,
      );
      final int saleId = await _db.insert(
        '''
        INSERT INTO sales (invoice_no, customer_id, occurred_at, subtotal_minor,
          discount_minor, tax_minor, total_minor, paid_minor, due_minor,
          cost_minor, status, note, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: <Variable<Object>>[
          Variable<String>(invoiceNo),
          Variable<int>(draft.customerId),
          Variable<int>(draft.date.millisecondsSinceEpoch),
          Variable<int>(totals.subtotalMinor),
          Variable<int>(totals.lineDiscountMinor + totals.documentDiscountMinor),
          Variable<int>(totals.taxMinor),
          Variable<int>(totals.totalMinor),
          Variable<int>(draft.paidMinor),
          Variable<int>(totals.totalMinor - draft.paidMinor),
          Variable<int>(totals.costMinor),
          Variable<String>(status),
          Variable<String>(draft.note.trim()),
          Variable<int>(now),
          Variable<int>(now),
        ],
      );

      for (int i = 0; i < draft.lines.length; i++) {
        final SaleLineDraft line = draft.lines[i];
        final InvoiceLineResult result = totals.lines[i];
        final String description = line.description.trim().isEmpty
            ? 'Item'
            : line.description.trim();
        await _db.insert(
          '''
          INSERT INTO sale_items (sale_id, product_id, description, quantity,
            unit_price_minor, discount_minor, tax_rate_bps, line_total_minor,
            unit_cost_minor)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: <Variable<Object>>[
            Variable<int>(saleId),
            Variable<int>(line.productId),
            Variable<String>(description),
            Variable<double>(line.quantity),
            Variable<int>(line.unitPriceMinor),
            Variable<int>(line.discountMinor),
            Variable<int>(line.taxRateBps),
            Variable<int>(result.totalMinor),
            Variable<int>(line.unitCostMinor),
          ],
        );

        if (line.productId != null) {
          final bool isService = await _db
              .selectOne(
                'SELECT is_service FROM products WHERE id = ?',
                variables: <Variable<Object>>[Variable<int>(line.productId!)],
              )
              .then((Map<String, Object?>? row) => (row?.intOf('is_service') ?? 1) == 1);
          if (!isService) {
            await _db.insert(
              'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
              'movement_type, reference_type, reference_id, note, occurred_at, created_at) '
              "VALUES (?, ?, ?, 'sale', 'sale', ?, ?, ?, ?)",
              variables: <Variable<Object>>[
                Variable<int>(line.productId!),
                Variable<double>(-line.quantity),
                Variable<int>(line.unitCostMinor),
                Variable<int>(saleId),
                Variable<String>(invoiceNo),
                Variable<int>(draft.date.millisecondsSinceEpoch),
                Variable<int>(now),
              ],
            );
          }
        }
      }

      if (draft.paidMinor > 0) {
        final int accountId = draft.accountId ??
            (await _accounts.defaultAccount())?.id ??
            (throw const AppException('accountRequired'));
        await _db.insert(
          'INSERT INTO payments (party_type, party_id, sale_id, account_id, '
          'amount_minor, occurred_at, method, reference, note, created_at) '
          "VALUES ('customer', ?, ?, ?, ?, ?, 'cash', ?, 'Invoice payment', ?)",
          variables: <Variable<Object>>[
            Variable<int>(draft.customerId ?? 0),
            Variable<int>(saleId),
            Variable<int>(accountId),
            Variable<int>(draft.paidMinor),
            Variable<int>(draft.date.millisecondsSinceEpoch),
            Variable<String>(invoiceNo),
            Variable<int>(now),
          ],
        );
      }

      await _db.log(
        entityType: 'sale',
        entityId: saleId,
        action: 'create',
        details: '$invoiceNo · ${totals.totalMinor}',
      );
      return saleId;
    });
  }

  /// Records a payment against an invoice and refreshes its paid/due/status.
  Future<void> addPayment({
    required int saleId,
    required int amountMinor,
    required int accountId,
    DateTime? date,
    String method = 'cash',
    String note = '',
  }) async {
    if (amountMinor <= 0) throw const AppException(ErrorCodes.positive);
    final int now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final Map<String, Object?>? sale = await _db.selectOne(
        'SELECT total_minor, paid_minor, customer_id, invoice_no, due_minor FROM sales WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      if (sale == null) throw const AppException(ErrorCodes.notFound);
      final int total = sale.intOf('total_minor');
      final int paid = sale.intOf('paid_minor');
      if (amountMinor > total - paid) {
        throw const AppException(ErrorCodes.amount);
      }
      final int newPaid = paid + amountMinor;
      await _db.insert(
        'INSERT INTO payments (party_type, party_id, sale_id, account_id, '
        'amount_minor, occurred_at, method, reference, note, created_at) '
        "VALUES ('customer', ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        variables: <Variable<Object>>[
          Variable<int>(sale.intOf('customer_id')),
          Variable<int>(saleId),
          Variable<int>(accountId),
          Variable<int>(amountMinor),
          Variable<int>((date ?? DateTime.now()).millisecondsSinceEpoch),
          Variable<String>(method),
          Variable<String>(sale.stringOf('invoice_no')),
          Variable<String>(note),
          Variable<int>(now),
        ],
      );
      await _db.write(
        'UPDATE sales SET paid_minor = ?, due_minor = ?, status = ?, updated_at = ? WHERE id = ?',
        variables: <Variable<Object>>[
          Variable<int>(newPaid),
          Variable<int>(total - newPaid),
          Variable<String>(InvoiceCalculator.statusFor(total, newPaid)),
          Variable<int>(now),
          Variable<int>(saleId),
        ],
      );
      await _db.log(
        entityType: 'sale',
        entityId: saleId,
        action: 'payment',
        details: '$amountMinor',
      );
    });
  }

  /// Records a partial/full sales return. Returned quantities go back into
  /// stock; an account means the money was refunded in cash.
  Future<int> createReturn({
    required int saleId,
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
      final Map<String, Object?>? sale = await _db.selectOne(
        'SELECT id, invoice_no, customer_id FROM sales WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      if (sale == null) throw const AppException(ErrorCodes.notFound);

      final List<Map<String, Object?>> items = await _db.selectRows(
        'SELECT * FROM sale_items WHERE sale_id = ?',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );

      int total = 0;
      int cost = 0;
      final List<Map<String, Object?>> selected = <Map<String, Object?>>[];
      for (final Map<String, Object?> item in items) {
        final double? qty = quantities[item.intOf('id')];
        if (qty == null) continue;
        if (qty > item.doubleOf('quantity')) {
          throw const AppException(ErrorCodes.quantity);
        }
        final int lineTotal =
            (qty * item.intOf('unit_price_minor')).round();
        total += lineTotal;
        cost += (qty * item.intOf('unit_cost_minor')).round();
        selected.add(<String, Object?>{...item, 'return_qty': qty, 'line_total': lineTotal});
      }
      if (selected.isEmpty) throw const AppException(ErrorCodes.required);

      final String returnNo = await _sequences.nextNumber('sale_return');
      final int returnId = await _db.insert(
        'INSERT INTO sales_returns (return_no, sale_id, customer_id, account_id, '
        'occurred_at, total_minor, cost_minor, note, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(returnNo),
          Variable<int>(saleId),
          Variable<int>(sale.intOrNull('customer_id')),
          Variable<int>(accountId),
          Variable<int>(when.millisecondsSinceEpoch),
          Variable<int>(total),
          Variable<int>(cost),
          Variable<String>(note.trim()),
          Variable<int>(now),
        ],
      );

      for (final Map<String, Object?> item in selected) {
        final double qty = item.doubleOf('return_qty');
        await _db.insert(
          'INSERT INTO sale_return_items (return_id, product_id, description, '
          'quantity, unit_price_minor, unit_cost_minor, line_total_minor) '
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
          variables: <Variable<Object>>[
            Variable<int>(returnId),
            Variable<int>(item.intOrNull('product_id')),
            Variable<String>(item.stringOf('description')),
            Variable<double>(qty),
            Variable<int>(item.intOf('unit_price_minor')),
            Variable<int>(item.intOf('unit_cost_minor')),
            Variable<int>(item.intOf('line_total')),
          ],
        );
        final int? productId = item.intOrNull('product_id');
        if (productId != null) {
          await _db.insert(
            'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
            'movement_type, reference_type, reference_id, note, occurred_at, created_at) '
            "VALUES (?, ?, ?, 'sale_return', 'sale_return', ?, ?, ?, ?)",
            variables: <Variable<Object>>[
              Variable<int>(productId),
              Variable<double>(qty),
              Variable<int>(item.intOf('unit_cost_minor')),
              Variable<int>(returnId),
              Variable<String>(returnNo),
              Variable<int>(when.millisecondsSinceEpoch),
              Variable<int>(now),
            ],
          );
        }
      }

      await _db.log(
        entityType: 'sale_return',
        entityId: returnId,
        action: 'create',
        details: '$returnNo · $total',
      );
      return returnId;
    });
  }

  /// Deletes an invoice and reverses its stock movements. Payments are removed
  /// with it (the UI confirms first).
  Future<void> delete(int saleId) async {
    await _db.transaction(() async {
      await _db.write(
        "DELETE FROM stock_movements WHERE reference_type = 'sale' AND reference_id = ?",
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      await _db.write(
        "DELETE FROM stock_movements WHERE reference_type = 'sale_return' AND "
        'reference_id IN (SELECT id FROM sales_returns WHERE sale_id = ?)',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      await _db.write(
        'DELETE FROM payments WHERE sale_id = ?',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      await _db.write(
        'DELETE FROM sales WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(saleId)],
      );
      await _db.log(entityType: 'sale', entityId: saleId, action: 'delete');
    });
  }

  /// Daily totals for the dashboard trend chart.
  Future<List<MapEntry<DateTime, int>>> dailyTotals({
    required DateTime from,
    required DateTime to,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT occurred_at, total_minor FROM sales
      WHERE occurred_at BETWEEN ? AND ?
      ''',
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
