import 'package:arvion/core/database/app_database.dart';
import 'package:arvion/core/database/schema.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/features/parties/party.dart';
import 'package:arvion/features/parties/party_repository.dart';
import 'package:arvion/features/products/product.dart';
import 'package:arvion/features/products/product_repository.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';

/// SQLite must be present on the host for these tests. `flutter test` on
/// Windows/macOS/Linux normally provides it; if it is missing the tests are
/// reported as skipped instead of failing for an environment reason.
bool sqliteReady = false;

void main() {
  setUpAll(() async {
    try {
      final AppDatabase db = AppDatabase.memory();
      await db.selectRows('SELECT 1 AS value');
      await db.close();
      sqliteReady = true;
    } catch (_) {
      sqliteReady = false;
    }
  });

  group('schema', () {
    late AppDatabase db;

    setUp(() async {
      if (!sqliteReady) return;
      db = AppDatabase.memory();
      // Touch the schema so migrations run before assertions.
      await db.selectRows('SELECT COUNT(*) AS value FROM products');
    });

    tearDown(() async {
      if (sqliteReady) await db.close();
    });

    test('creates every table and seeds master data', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final List<Map<String, Object?>> tables = await db.selectRows(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final Set<String> names =
          tables.map((Map<String, Object?> row) => row['name']! as String).toSet();
      for (final String table in <String>[
        'business_profile',
        'customers',
        'suppliers',
        'categories',
        'units',
        'products',
        'stock_movements',
        'sales',
        'sale_items',
        'sales_returns',
        'sale_return_items',
        'purchases',
        'purchase_items',
        'purchase_returns',
        'purchase_return_items',
        'payments',
        'expenses',
        'expense_categories',
        'accounts',
        'account_transfers',
        'document_sequences',
        'audit_logs',
        'app_settings',
      ]) {
        expect(names, contains(table), reason: 'missing table $table');
      }

      final int units = await db.scalarInt('SELECT COUNT(*) AS value FROM units');
      final int categories =
          await db.scalarInt('SELECT COUNT(*) AS value FROM categories');
      final int sequences =
          await db.scalarInt('SELECT COUNT(*) AS value FROM document_sequences');
      expect(units, greaterThan(0));
      expect(categories, greaterThan(0));
      expect(sequences, kSeedStatements.isNotEmpty ? greaterThan(0) : 0);
    });

    test('profile row can be written and read back', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final ProfileRepository profiles = ProfileRepository(db);
      await profiles.save(
        const BusinessProfile(name: 'ARVION Test', setupComplete: true),
      );
      final BusinessProfile loaded = await profiles.load();
      expect(loaded.name, 'ARVION Test');
      expect(loaded.setupComplete, isTrue);
    });

    test('foreign keys are enforced', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      await expectLater(
        db.insert(
          'INSERT INTO products (name, category_id, created_at, updated_at) '
          'VALUES (?, ?, ?, ?)',
          variables: const <Variable<Object>>[
            Variable<String>('Broken'),
            Variable<int>(9999),
            Variable<int>(0),
            Variable<int>(0),
          ],
        ),
        throwsA(anything),
      );
    });

    test('duplicate SKU is rejected by the unique index', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final ProductRepository products = ProductRepository(db);
      await products.save(const Product(name: 'Rice', sku: 'SKU-1'));
      await expectLater(
        products.save(const Product(name: 'Rice 2', sku: 'SKU-1')),
        throwsA(anything),
      );
    });

    test('a failed transaction leaves no partial rows', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final PartyRepository customers = PartyRepository(db, PartyKind.customer);
      await expectLater(
        db.transaction(() async {
          await customers.save(const Party(name: 'Rollback Customer'));
          throw StateError('boom');
        }),
        throwsA(isA<StateError>()),
      );
      final int count =
          await db.scalarInt('SELECT COUNT(*) AS value FROM customers');
      expect(count, 0);
      final int logs =
          await db.scalarInt('SELECT COUNT(*) AS value FROM audit_logs');
      expect(logs, 0, reason: 'audit rows belong to the same transaction');
    });

    test('CRUD round trip for a customer', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final PartyRepository customers = PartyRepository(db, PartyKind.customer);
      final int id = await customers.save(
        const Party(name: 'Rahim', phone: '01700000000'),
      );
      final List<Party> found = await customers.search(query: 'Rahim');
      expect(found, hasLength(1));
      expect(found.single.phone, '01700000000');

      await customers.save(found.single.copyWith(id: id, address: 'Dhaka'));
      final Party? updated = await customers.byId(id);
      expect(updated?.address, 'Dhaka');

      await customers.delete(id);
      expect(await customers.byId(id), isNull);
    });

    test('stock movements stay the single source of truth', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 not available');
      final ProductRepository products = ProductRepository(db);
      final int id = await products.save(
        const Product(name: 'Oil', purchasePriceMinor: 15000, openingStock: 4),
      );
      expect(await products.stockOf(id), 4);
      await db.insert(
        'INSERT INTO stock_movements (product_id, quantity, unit_cost_minor, '
        'movement_type, reference_type, occurred_at, created_at) '
        "VALUES (?, ?, ?, 'adjustment', 'manual', ?, ?)",
        variables: <Variable<Object>>[
          Variable<int>(id),
          const Variable<double>(-1.5),
          const Variable<int>(15000),
          const Variable<int>(0),
          const Variable<int>(0),
        ],
      );
      expect(await products.stockOf(id), 2.5);
      final Product loaded = (await products.byId(id))!;
      expect(loaded.currentStock, 2.5);
    });
  });
}
