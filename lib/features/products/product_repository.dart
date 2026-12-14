import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import 'product.dart';

class ProductRepository {
  ProductRepository(this._db);

  final AppDatabase _db;

  /// Stock is always derived from the ledger, never stored twice.
  static const String _stockSubquery =
      'COALESCE((SELECT SUM(quantity) FROM stock_movements m WHERE m.product_id = p.id), 0)';

  Future<List<Product>> search({
    String query = '',
    bool lowStockOnly = false,
    bool includeInactive = false,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.*, $_stockSubquery AS current_stock,
             c.name AS category_name, u.short_name AS unit_short_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      LEFT JOIN units u ON u.id = p.unit_id
      WHERE (? = '' OR p.name LIKE ? OR IFNULL(p.sku, '') LIKE ? OR IFNULL(p.barcode, '') LIKE ?)
        ${includeInactive ? '' : 'AND p.is_active = 1'}
      ORDER BY p.name COLLATE NOCASE
      ''',
      variables: <Variable<Object>>[
        Variable<String>(query.trim()),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
      ],
    );
    final List<Product> products =
        rows.map(Product.fromMap).toList(growable: false);
    if (!lowStockOnly) return products;
    return products
        .where((Product p) => !p.isService && p.currentStock <= p.minStock)
        .toList(growable: false);
  }

  Future<Product?> byId(int id) async {
    final Map<String, Object?>? row = await _db.selectOne(
      '''
      SELECT p.*, $_stockSubquery AS current_stock,
             c.name AS category_name, u.short_name AS unit_short_name
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      LEFT JOIN units u ON u.id = p.unit_id
      WHERE p.id = ?
      ''',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    return row == null ? null : Product.fromMap(row);
  }

  Future<double> stockOf(int productId) async {
    final Map<String, Object?>? row = await _db.selectOne(
      'SELECT COALESCE(SUM(quantity), 0) AS value FROM stock_movements WHERE product_id = ?',
      variables: <Variable<Object>>[Variable<int>(productId)],
    );
    return row?.doubleOf('value') ?? 0;
  }

  /// Inserts or updates a product. A new product with opening stock also writes
  /// an opening stock movement so the ledger stays the single source of truth.
  Future<int> save(Product product) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final String? sku = product.sku.trim().isEmpty ? null : product.sku.trim();
    if (sku != null) {
      final int duplicates = await _db.scalarInt(
        'SELECT COUNT(*) AS value FROM products WHERE sku = ? AND id <> ?',
        variables: <Variable<Object>>[
          Variable<String>(sku),
          Variable<int>(product.id ?? -1),
        ],
      );
      if (duplicates > 0) throw const AppException(ErrorCodes.duplicateSku);
    }

    if (product.id == null) {
      final int id = await _db.insert(
        '''
        INSERT INTO products (name, sku, barcode, category_id, unit_id, description,
          purchase_price_minor, sale_price_minor, opening_stock, min_stock,
          is_service, image_path, is_active, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: <Variable<Object>>[
          Variable<String>(product.name.trim()),
          Variable<String>(sku),
          Variable<String>(product.barcode.trim().isEmpty ? null : product.barcode.trim()),
          Variable<int>(product.categoryId),
          Variable<int>(product.unitId),
          Variable<String>(product.description.trim()),
          Variable<int>(product.purchasePriceMinor),
          Variable<int>(product.salePriceMinor),
          Variable<double>(product.openingStock),
          Variable<double>(product.minStock),
          Variable<int>(product.isService ? 1 : 0),
          Variable<String>(product.imagePath),
          Variable<int>(product.isActive ? 1 : 0),
          Variable<int>(now),
          Variable<int>(now),
        ],
      );
      if (!product.isService && product.openingStock != 0) {
        await _db.insert(
          'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
          'movement_type, reference_type, reference_id, note, occurred_at, created_at) '
          "VALUES (?, ?, ?, 'opening', 'product', ?, 'Opening stock', ?, ?)",
          variables: <Variable<Object>>[
            Variable<int>(id),
            Variable<double>(product.openingStock),
            Variable<int>(product.purchasePriceMinor),
            Variable<int>(id),
            Variable<int>(now),
            Variable<int>(now),
          ],
        );
      }
      await _db.log(
        entityType: 'product',
        entityId: id,
        action: 'create',
        details: product.name,
      );
      return id;
    }

    await _db.write(
      '''
      UPDATE products SET name = ?, sku = ?, barcode = ?, category_id = ?, unit_id = ?,
        description = ?, purchase_price_minor = ?, sale_price_minor = ?, min_stock = ?,
        is_service = ?, image_path = ?, is_active = ?, updated_at = ?
      WHERE id = ?
      ''',
      variables: <Variable<Object>>[
        Variable<String>(product.name.trim()),
        Variable<String>(sku),
        Variable<String>(product.barcode.trim().isEmpty ? null : product.barcode.trim()),
        Variable<int>(product.categoryId),
        Variable<int>(product.unitId),
        Variable<String>(product.description.trim()),
        Variable<int>(product.purchasePriceMinor),
        Variable<int>(product.salePriceMinor),
        Variable<double>(product.minStock),
        Variable<int>(product.isService ? 1 : 0),
        Variable<String>(product.imagePath),
        Variable<int>(product.isActive ? 1 : 0),
        Variable<int>(now),
        Variable<int>(product.id!),
      ],
    );
    await _db.log(
      entityType: 'product',
      entityId: product.id,
      action: 'update',
      details: product.name,
    );
    return product.id!;
  }

  Future<void> delete(int id) async {
    final int used = await _db.scalarInt(
      'SELECT (SELECT COUNT(*) FROM sale_items WHERE product_id = ?) + '
      '(SELECT COUNT(*) FROM purchase_items WHERE product_id = ?) AS value',
      variables: <Variable<Object>>[
        Variable<int>(id),
        Variable<int>(id),
      ],
    );
    if (used > 0) throw const AppException(ErrorCodes.hasTransactions);
    await _db.write(
      'DELETE FROM products WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    await _db.log(entityType: 'product', entityId: id, action: 'delete');
  }

  // --- Categories & units ----------------------------------------------------

  Future<List<Category>> categories() async {
    final List<Map<String, Object?>> rows =
        await _db.selectRows('SELECT * FROM categories ORDER BY name COLLATE NOCASE');
    return rows.map(Category.fromMap).toList(growable: false);
  }

  Future<int> saveCategory(Category category) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (category.id == null) {
      return _db.insert(
        'INSERT INTO categories (name, created_at) VALUES (?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(category.name.trim()),
          Variable<int>(now),
        ],
      );
    }
    await _db.write(
      'UPDATE categories SET name = ? WHERE id = ?',
      variables: <Variable<Object>>[
        Variable<String>(category.name.trim()),
        Variable<int>(category.id!),
      ],
    );
    return category.id!;
  }

  Future<void> deleteCategory(int id) async {
    await _db.write(
      'DELETE FROM categories WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
  }

  Future<List<Unit>> units() async {
    final List<Map<String, Object?>> rows =
        await _db.selectRows('SELECT * FROM units ORDER BY name COLLATE NOCASE');
    return rows.map(Unit.fromMap).toList(growable: false);
  }

  Future<int> saveUnit(Unit unit) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (unit.id == null) {
      return _db.insert(
        'INSERT INTO units (name, short_name, created_at) VALUES (?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<String>(unit.name.trim()),
          Variable<String>(unit.shortName.trim()),
          Variable<int>(now),
        ],
      );
    }
    await _db.write(
      'UPDATE units SET name = ?, short_name = ? WHERE id = ?',
      variables: <Variable<Object>>[
        Variable<String>(unit.name.trim()),
        Variable<String>(unit.shortName.trim()),
        Variable<int>(unit.id!),
      ],
    );
    return unit.id!;
  }

  Future<void> deleteUnit(int id) async {
    await _db.write(
      'DELETE FROM units WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
  }
}
