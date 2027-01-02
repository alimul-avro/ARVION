import 'dart:io';

import 'package:drift/drift.dart' show Variable;

import '../local_sync/db_sync.dart';
import '../local_sync/lan_transport.dart';
import '../local_sync/local_sync.dart';
import '../services/session.dart';
import 'app_database.dart';
import 'schema.dart';

/// What ARVION shares between the devices of one business. The app lock, the language, the theme
/// and the audit log stay on each device.
const List<SyncTable> arvionSyncTables = <SyncTable>[
  SyncTable(
    'business_profile',
    fixedId: true,
    files: {'logo_path'},
    local: {'pin_hash', 'pin_salt', 'last_backup_at', 'locale', 'theme_mode', 'updated_at'},
    hubWins: true,
  ),
  SyncTable('document_sequences', highest: {'next_number'}, hubWins: true),
  // Both devices start with an empty "Cash". Accounts that differ stay apart, so no opening
  // balance is lost.
  SyncTable('accounts', natural: ['name', 'type', 'opening_balance_minor']),
  SyncTable('customers'),
  SyncTable('suppliers'),
  SyncTable('categories', natural: ['name']),
  SyncTable('units', natural: ['name']),
  SyncTable('products', files: {'image_path'}, numbers: {'sku'}),
  SyncTable('sales', numbers: {'invoice_no'}),
  SyncTable('sale_items'),
  SyncTable('purchases', numbers: {'bill_no'}),
  SyncTable('purchase_items'),
  SyncTable(
    'payments',
    typedRefs: {
      'party_id': (type: 'party_type', tables: {'customer': 'customers', 'supplier': 'suppliers'}),
    },
  ),
  SyncTable('sales_returns', numbers: {'return_no'}),
  SyncTable('sale_return_items'),
  SyncTable('purchase_returns', numbers: {'return_no'}),
  SyncTable('purchase_return_items'),
  SyncTable(
    'stock_movements',
    typedRefs: {
      'reference_id': (
        type: 'reference_type',
        tables: {
          'product': 'products',
          'sale': 'sales',
          'sale_return': 'sales_returns',
          'purchase': 'purchases',
          'purchase_return': 'purchase_returns',
        },
      ),
    },
  ),
  SyncTable('expense_categories', natural: ['name']),
  SyncTable('expenses', files: {'attachment_path'}),
  SyncTable('account_transfers'),
];

const LanApp arvionLanApp = LanApp(
  id: 'arvion',
  name: 'ARVION',
  port: 47832,
  schema: kSchemaVersion,
);

/// Two devices can each take a payment for the same invoice while they are apart. Then the newer
/// invoice row knows only one of them, so paid, due and status follow from the payments.
Future<void> correctDocumentTotals(SyncDb tx, Set<String> tables) async {
  for (final (String table, String column) in <(String, String)>[
    ('sales', 'sale_id'),
    ('purchases', 'purchase_id'),
  ]) {
    if (!tables.contains(table) && !tables.contains('payments')) continue;
    await tx.execute('''
      WITH sums AS (
        SELECT d.id AS doc, d.total_minor AS total,
          MIN(d.total_minor, (SELECT COALESCE(SUM(p.amount_minor), 0) FROM payments p WHERE p.$column = d.id)) AS paid
        FROM $table d
      )
      UPDATE $table SET
        paid_minor = (SELECT paid FROM sums WHERE doc = $table.id),
        due_minor = (SELECT total - paid FROM sums WHERE doc = $table.id),
        status = (SELECT CASE WHEN paid <= 0 THEN 'unpaid' WHEN paid >= total THEN 'paid' ELSE 'partial' END
          FROM sums WHERE doc = $table.id)
      WHERE paid_minor <> (SELECT paid FROM sums WHERE doc = $table.id)
    ''');
  }
}

LocalSync arvionSync(
  AppSession session, {
  void Function()? onApplied,
  bool testNetwork = false,
  bool? isPhone,
  int? port,
}) =>
    LocalSync(
      app: arvionLanApp,
      tables: arvionSyncTables,
      // A restored backup replaces the database of the session.
      db: () async => DriftSyncDb(session.database),
      directory: () async => Directory(
        '${session.rootDirectory.path}${Platform.pathSeparator}local_sync',
      ),
      afterApply: correctDocumentTotals,
      onApplied: onApplied,
      testNetwork: testNetwork,
      isPhone: isPhone,
      port: port,
    );

/// Lets sync use the app's own database connection. Inside [transaction], drift sends every
/// statement of the same zone to that transaction.
class DriftSyncDb implements SyncDb {
  DriftSyncDb(this._db);
  final AppDatabase _db;

  @override
  Future<List<Row>> select(String sql, [List<Object?> args = const <Object?>[]]) =>
      _db.selectRows(sql, variables: <Variable<Object>>[for (final Object? a in args) Variable<Object>(a)]);

  @override
  Future<void> execute(String sql, [List<Object?> args = const <Object?>[]]) => _db.customStatement(sql, args);

  @override
  Future<T> transaction<T>(Future<T> Function(SyncDb tx) work) => _db.transaction(() => work(this));
}
