import 'dart:io';
import 'dart:typed_data';

import 'package:arvion/core/database/app_database.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/core/services/backup_service.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:arvion/core/services/session.dart';
import 'package:arvion/features/accounts/account.dart';
import 'package:arvion/features/accounts/account_repository.dart';
import 'package:arvion/features/parties/party.dart';
import 'package:arvion/features/parties/party_repository.dart';
import 'package:arvion/features/products/product.dart';
import 'package:arvion/features/products/product_repository.dart';
import 'package:arvion/features/purchases/purchase.dart';
import 'package:arvion/features/purchases/purchases_repository.dart';
import 'package:arvion/features/reports/report_models.dart';
import 'package:arvion/features/reports/reports_repository.dart';
import 'package:arvion/features/sales/sale.dart';
import 'package:arvion/features/sales/sales_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// The 14-step acceptance flow from the Stage 3 brief, exercised against a real
/// SQLite database (in memory, with a temporary directory for backup files).
///
/// Run with:  flutter test integration_test/business_flow_test.dart
/// or on a device:  flutter test integration_test
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('customer → product → purchase → sale → payment → report → backup → '
      'restore keeps the books consistent', () async {
    final Directory root = Directory(
      '${Directory.systemTemp.path}/arvion-flow-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);

    final AppSession session = AppSession.forTesting(root: root);
    addTearDown(() async {
      await session.close();
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    final AppDatabase db = session.database;
    final ProfileRepository profiles = ProfileRepository(db);
    final AccountRepository accounts = AccountRepository(db);
    final PartyRepository customers = PartyRepository(db, PartyKind.customer);
    final PartyRepository suppliers = PartyRepository(db, PartyKind.supplier);
    final ProductRepository products = ProductRepository(db);
    final SalesRepository sales = SalesRepository(db, profiles, accounts);
    final PurchasesRepository purchases =
        PurchasesRepository(db, profiles, accounts);
    final ReportsRepository reports = ReportsRepository(db);

    // 1. Business setup + accounts (what onboarding writes).
    await profiles.save(
      const BusinessProfile(name: 'Flow Business', setupComplete: true),
    );
    final int cashId = await accounts.save(const Account(name: 'Cash'));

    // 2. Create a customer.
    final int customerId = await customers.save(
      const Party(name: 'Flow Customer', phone: '01711111111'),
    );
    expect(await customers.byId(customerId), isNotNull);

    // 3. Create a supplier.
    final int supplierId = await suppliers.save(const Party(name: 'Flow Supplier'));
    expect(await suppliers.byId(supplierId), isNotNull);

    // 4. Create a product with opening stock.
    final int productId = await products.save(
      const Product(
        name: 'Flow Product',
        sku: 'FLOW-1',
        purchasePriceMinor: 50000,
        salePriceMinor: 80000,
        openingStock: 5,
        minStock: 2,
      ),
    );
    expect(await products.stockOf(productId), 5);

    // 5. Record a purchase of 10 units and verify the stock increase.
    final int purchaseId = await purchases.create(
      PurchaseDraft(
        supplierId: supplierId,
        accountId: cashId,
        paidMinor: 200000,
        lines: <PurchaseLineDraft>[
          PurchaseLineDraft(
            productId: productId,
            description: 'Flow Product',
            quantity: 10,
            unitPriceMinor: 50000,
          ),
        ],
      ),
    );
    expect(await products.stockOf(productId), 15);
    final Purchase purchase = (await purchases.byId(purchaseId))!;
    expect(purchase.totalMinor, 500000);
    expect(purchase.dueMinor, 300000);

    // 6. Create a sale of 4 units.
    final int saleId = await sales.create(
      SaleDraft(
        customerId: customerId,
        accountId: cashId,
        paidMinor: 100000,
        lines: <SaleLineDraft>[
          SaleLineDraft(
            productId: productId,
            description: 'Flow Product',
            quantity: 4,
            unitPriceMinor: 80000,
            unitCostMinor: 50000,
          ),
        ],
      ),
    );
    // 7. Verify the stock decrease.
    expect(await products.stockOf(productId), 11);

    // 8. Record a partial payment against the invoice.
    await sales.addPayment(
      saleId: saleId,
      amountMinor: 100000,
      accountId: cashId,
      method: 'cash',
    );

    // 9. Verify the outstanding balance.
    final Sale sale = (await sales.byId(saleId))!;
    expect(sale.totalMinor, 320000);
    expect(sale.paidMinor, 200000);
    expect(sale.dueMinor, 120000);
    expect(sale.status, 'partial');
    expect(await customers.outstanding(customerId), 120000);

    // 10. Invoice data is complete (the PDF builder consumes exactly this).
    expect(sale.invoiceNo, isNotEmpty);
    expect(sale.items, hasLength(1));

    // 11. Generate a report over the same data.
    final DateTime now = DateTime.now();
    final ReportTable salesReport = await reports.sales(
      from: now.subtract(const Duration(days: 1)),
      to: now.add(const Duration(days: 1)),
    );
    expect(salesReport.rows, hasLength(1));
    expect(salesReport.isEmpty, isFalse);

    // 12. Create a backup.
    final BackupService backup = BackupService(session);
    final Uint8List bytes = await backup.createBackupBytes();
    expect(bytes, isNotEmpty);
    final BackupInspection inspection = await backup.inspect(bytes);
    expect(inspection.checksumVerified, isTrue);
    expect(inspection.manifest.counts['sales'], 1);

    // 13. Restore it (with the safety copy the service writes first).
    await customers.save(const Party(name: 'After Backup'));
    expect((await customers.search()).length, 2);
    await backup.restore(inspection);

    // 14. Verify restored data through the reopened database.
    final AppDatabase restored = session.database;
    final int customerCount =
        await restored.scalarInt('SELECT COUNT(*) AS value FROM customers');
    expect(customerCount, 1, reason: 'the post-backup customer must disappear');
    final int saleCount =
        await restored.scalarInt('SELECT COUNT(*) AS value FROM sales');
    expect(saleCount, 1);
    final ProductRepository restoredProducts = ProductRepository(restored);
    expect(await restoredProducts.stockOf(productId), 11);

    final PartyRepository restoredCustomers =
        PartyRepository(restored, PartyKind.customer);
    expect(await restoredCustomers.search(), hasLength(1));
    expect(await restoredCustomers.outstanding(customerId), 120000);

    // Audit trail survived the round trip too.
    final int logs = await restored.scalarInt(
      'SELECT COUNT(*) AS value FROM audit_logs',
    );
    expect(logs, greaterThan(0));
  });
}
