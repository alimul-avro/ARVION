import 'package:arvion/core/database/app_database.dart';
import 'package:arvion/core/errors/app_exception.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:arvion/features/accounts/account.dart';
import 'package:arvion/features/accounts/account_repository.dart';
import 'package:arvion/features/parties/party.dart';
import 'package:arvion/features/parties/party_repository.dart';
import 'package:arvion/features/payments/payments_repository.dart';
import 'package:arvion/features/products/product.dart';
import 'package:arvion/features/products/product_repository.dart';
import 'package:arvion/features/purchases/purchase.dart';
import 'package:arvion/features/purchases/purchases_repository.dart';
import 'package:arvion/features/sales/sale.dart';
import 'package:arvion/features/sales/sales_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// End-to-end repository tests: stock, dues and payments must stay consistent
/// across sales, purchases and returns.
bool sqliteReady = false;

class _Harness {
  _Harness(this.db)
      : profiles = ProfileRepository(db),
        accounts = AccountRepository(db),
        customers = PartyRepository(db, PartyKind.customer),
        suppliers = PartyRepository(db, PartyKind.supplier),
        products = ProductRepository(db),
        payments = PaymentsRepository(db);

  final AppDatabase db;
  final ProfileRepository profiles;
  final AccountRepository accounts;
  final PartyRepository customers;
  final PartyRepository suppliers;
  final ProductRepository products;
  final PaymentsRepository payments;

  SalesRepository get sales => SalesRepository(db, profiles, accounts);
  PurchasesRepository get purchases =>
      PurchasesRepository(db, profiles, accounts);
}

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

  late AppDatabase db;
  late _Harness h;

  setUp(() async {
    if (!sqliteReady) return;
    db = AppDatabase.memory();
    await db.selectRows('SELECT COUNT(*) AS value FROM products');
    h = _Harness(db);
    await h.profiles.save(
      const BusinessProfile(name: 'Test Business', setupComplete: true),
    );
    await h.accounts.save(const Account(name: 'Cash'));
  });

  tearDown(() async {
    if (sqliteReady) await db.close();
  });

  test('sale reduces stock, records payment and tracks the due', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');
    final int customerId = await h.customers.save(const Party(name: 'Karim'));
    final int productId = await h.products.save(
      const Product(
        name: 'Rice 25kg',
        purchasePriceMinor: 150000,
        salePriceMinor: 180000,
        openingStock: 10,
      ),
    );
    final int accountId = (await h.accounts.defaultAccount())!.id!;

    final int saleId = await h.sales.create(
      SaleDraft(
        customerId: customerId,
        accountId: accountId,
        paidMinor: 100000,
        lines: <SaleLineDraft>[
          SaleLineDraft(
            productId: productId,
            description: 'Rice 25kg',
            quantity: 3,
            unitPriceMinor: 180000,
            unitCostMinor: 150000,
          ),
        ],
      ),
    );

    final Sale sale = (await h.sales.byId(saleId))!;
    expect(sale.totalMinor, 540000);
    expect(sale.paidMinor, 100000);
    expect(sale.dueMinor, 440000);
    expect(sale.status, 'partial');
    expect(await h.products.stockOf(productId), 7);

    await h.sales.addPayment(
      saleId: saleId,
      amountMinor: 440000,
      accountId: accountId,
    );
    final Sale paid = (await h.sales.byId(saleId))!;
    expect(paid.dueMinor, 0);
    expect(paid.status, 'paid');

    final Account cash = (await h.accounts.byId(accountId))!;
    expect(cash.balanceMinor, 540000);
  });

  test('a sale cannot take more stock than exists', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');
    final int productId = await h.products.save(
      const Product(name: 'Lentil', salePriceMinor: 12000, openingStock: 2),
    );
    await expectLater(
      h.sales.create(
        SaleDraft(
          lines: <SaleLineDraft>[
            SaleLineDraft(
              productId: productId,
              description: 'Lentil',
              quantity: 5,
              unitPriceMinor: 12000,
            ),
          ],
        ),
      ),
      throwsA(isA<AppException>()),
    );
    final int sales = await db.scalarInt('SELECT COUNT(*) AS value FROM sales');
    expect(sales, 0, reason: 'the failed sale must not be persisted');
    expect(await h.products.stockOf(productId), 2);
  });

  test('a partial return puts stock back', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');
    final int productId = await h.products.save(
      const Product(name: 'Sugar', salePriceMinor: 9000, openingStock: 20),
    );
    final int saleId = await h.sales.create(
      SaleDraft(
        lines: <SaleLineDraft>[
          SaleLineDraft(
            productId: productId,
            description: 'Sugar',
            quantity: 10,
            unitPriceMinor: 9000,
            unitCostMinor: 7000,
          ),
        ],
      ),
    );
    final Sale sale = (await h.sales.byId(saleId))!;
    expect(await h.products.stockOf(productId), 10);

    await h.sales.createReturn(
      saleId: saleId,
      quantitiesByItemId: <int, double>{sale.items.single.id: 4},
    );
    expect(await h.products.stockOf(productId), 14);
  });

  test('purchase increases stock and the supplier payable', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');
    final int supplierId = await h.suppliers.save(const Party(name: 'Supplier A'));
    final int productId = await h.products.save(
      const Product(name: 'Flour', purchasePriceMinor: 5000),
    );
    final int purchaseId = await h.purchases.create(
      PurchaseDraft(
        supplierId: supplierId,
        paidMinor: 10000,
        lines: <PurchaseLineDraft>[
          PurchaseLineDraft(
            productId: productId,
            description: 'Flour',
            quantity: 6,
            unitPriceMinor: 5000,
          ),
        ],
      ),
    );
    final Purchase purchase = (await h.purchases.byId(purchaseId))!;
    expect(purchase.totalMinor, 30000);
    expect(purchase.dueMinor, 20000);
    expect(await h.products.stockOf(productId), 6);

    final PartyWithBalance supplier = (await h.suppliers.searchWithBalances())
        .firstWhere((PartyWithBalance row) => row.party.id == supplierId);
    expect(supplier.balanceMinor, 20000);
  });

  test('on-account payment reduces the customer balance', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');
    final int customerId = await h.customers.save(
      const Party(name: 'Nasrin', openingBalanceMinor: 50000),
    );
    final int accountId = (await h.accounts.defaultAccount())!.id!;
    await h.payments.record(
      partyType: 'customer',
      partyId: customerId,
      accountId: accountId,
      amountMinor: 20000,
    );
    final PartyWithBalance row = (await h.customers.searchWithBalances()).single;
    expect(row.balanceMinor, 30000);
    expect(await h.customers.outstanding(customerId), 30000);
  });
}
