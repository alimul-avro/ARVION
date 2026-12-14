import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../products/product.dart';

@immutable
class StockMovement {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCostMinor,
    required this.type,
    required this.date,
    this.reference,
    this.note = '',
  });

  final int id;
  final int productId;
  final String productName;
  final double quantity;
  final int unitCostMinor;
  final String type;
  final DateTime date;
  final String? reference;
  final String note;

  bool get isInflow => quantity > 0;

  factory StockMovement.fromMap(Map<String, Object?> map) => StockMovement(
        id: map.intOf('id'),
        productId: map.intOf('product_id'),
        productName: map.stringOf('product_name'),
        quantity: map.doubleOf('quantity'),
        unitCostMinor: map.intOf('unit_cost_minor'),
        type: map.stringOf('movement_type'),
        date: DateTime.fromMillisecondsSinceEpoch(map.intOf('occurred_at')),
        reference: map.stringOrNull('reference_id')?.toString(),
        note: map.stringOf('note'),
      );
}

class InventoryRepository {
  InventoryRepository(this._db);

  final AppDatabase _db;

  Future<List<StockMovement>> ledger({
    int? productId,
    DateTime? from,
    DateTime? to,
    int limit = 300,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT m.*, p.name AS product_name
      FROM stock_movements m
      JOIN products p ON p.id = m.product_id
      WHERE (? IS NULL OR m.product_id = ?)
        AND m.occurred_at BETWEEN ? AND ?
      ORDER BY m.occurred_at DESC, m.id DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(productId),
        Variable<int>(productId),
        Variable<int>((from ?? DateTime(2000)).millisecondsSinceEpoch),
        Variable<int>((to ?? DateTime(2100)).millisecondsSinceEpoch),
        Variable<int>(limit),
      ],
    );
    return rows.map(StockMovement.fromMap).toList(growable: false);
  }

  /// Manual stock in / stock out / correction.
  /// [quantity] is signed: positive increases stock, negative decreases it.
  Future<void> adjust({
    required int productId,
    required double quantity,
    required String reason,
    DateTime? date,
    int unitCostMinor = 0,
  }) async {
    if (quantity == 0) throw const AppException(ErrorCodes.quantity);
    final int now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final Map<String, Object?>? product = await _db.selectOne(
        'SELECT name, is_service FROM products WHERE id = ?',
        variables: <Variable<Object>>[Variable<int>(productId)],
      );
      if (product == null) throw const AppException(ErrorCodes.notFound);
      if (product.intOf('is_service') == 1) {
        throw const AppException(ErrorCodes.quantity);
      }
      if (quantity < 0) {
        final double available = await _db
            .selectOne(
              'SELECT COALESCE(SUM(quantity), 0) AS value FROM stock_movements WHERE product_id = ?',
              variables: <Variable<Object>>[Variable<int>(productId)],
            )
            .then((Map<String, Object?>? row) => row?.doubleOf('value') ?? 0);
        if (available + quantity < 0) {
          throw const AppException(ErrorCodes.insufficientStock);
        }
      }
      await _db.insert(
        'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
        'movement_type, reference_type, note, occurred_at, created_at) '
        "VALUES (?, ?, ?, 'adjustment', 'manual', ?, ?, ?)",
        variables: <Variable<Object>>[
          Variable<int>(productId),
          Variable<double>(quantity),
          Variable<int>(unitCostMinor),
          Variable<String>(reason.trim()),
          Variable<int>((date ?? DateTime.now()).millisecondsSinceEpoch),
          Variable<int>(now),
        ],
      );
      await _db.log(
        entityType: 'stock',
        entityId: productId,
        action: 'adjustment',
        details: '${product.stringOf('name')} · $quantity',
      );
    });
  }

  Future<List<Product>> lowStock() async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.*, COALESCE((SELECT SUM(quantity) FROM stock_movements m
                            WHERE m.product_id = p.id), 0) AS current_stock,
             c.name AS category_name, u.short_name AS unit_short_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      LEFT JOIN units u ON u.id = p.unit_id
      WHERE p.is_active = 1 AND p.is_service = 0
        AND COALESCE((SELECT SUM(quantity) FROM stock_movements m
                      WHERE m.product_id = p.id), 0) <= p.min_stock
      ORDER BY current_stock ASC, p.name COLLATE NOCASE
      ''',
    );
    return rows.map(Product.fromMap).toList(growable: false);
  }

  /// Stock valuation at each product's purchase price.
  Future<int> valuationMinor() async {
    return _db.scalarInt(
      '''
      SELECT CAST(COALESCE(SUM(
        COALESCE((SELECT SUM(quantity) FROM stock_movements m WHERE m.product_id = p.id), 0)
        * p.purchase_price_minor
      ), 0) AS INTEGER) AS value
      FROM products p
      WHERE p.is_service = 0 AND p.is_active = 1
      ''',
    );
  }

  Future<int> trackedItemCount() async {
    return _db.scalarInt(
      'SELECT COUNT(*) AS value FROM products WHERE is_service = 0 AND is_active = 1',
    );
  }

  Future<double> totalUnits() async {
    final Map<String, Object?>? row = await _db.selectOne(
      '''
      SELECT COALESCE(SUM(COALESCE((SELECT SUM(quantity) FROM stock_movements m
                                   WHERE m.product_id = p.id), 0)), 0) AS value
      FROM products p WHERE p.is_service = 0 AND p.is_active = 1
      ''',
    );
    return row?.doubleOf('value') ?? 0;
  }
}
