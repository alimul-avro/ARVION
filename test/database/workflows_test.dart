import 'dart:convert';
import 'dart:typed_data';

import 'package:arvion/core/database/app_database.dart';
import 'package:arvion/core/errors/app_exception.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/core/services/export_service.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:arvion/features/accounts/account.dart';
import 'package:arvion/features/accounts/account_repository.dart';
import 'package:arvion/features/expenses/expense.dart';
import 'package:arvion/features/expenses/expenses_repository.dart';
import 'package:arvion/features/parties/party.dart';
import 'package:arvion/features/parties/party_repository.dart';
import 'package:arvion/features/products/product.dart';
import 'package:arvion/features/products/product_repository.dart';
import 'package:arvion/features/reports/report_models.dart';
import 'package:arvion/features/reports/reports_repository.dart';
import 'package:arvion/features/sales/sale.dart';
import 'package:arvion/features/sales/sales_repository.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

bool sqliteReady = false;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
  late ProfileRepository profiles;
  late AccountRepository accounts;
  late PartyRepository customers;
  late ProductRepository products;
  late SalesRepository sales;
  late ExpensesRepository expenses;
  late ReportsRepository reports;

  setUp(() async {
    if (!sqliteReady) return;
    db = AppDatabase.memory();
    await db.selectRows('SELECT COUNT(*) AS value FROM products');
    profiles = ProfileRepository(db);
    accounts = AccountRepository(db);
    customers = PartyRepository(db, PartyKind.customer);
    products = ProductRepository(db);
    sales = SalesRepository(db, profiles, accounts);
    expenses = ExpensesRepository(db);
    reports = ReportsRepository(db);
  });

  tearDown(() async {
    if (sqliteReady) await db.close();
  });

  test('theme and locale preferences persist across profile reload', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');

    for (final ThemeMode mode in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ]) {
      await profiles.save(
        BusinessProfile(
          name: 'ARVION Demo',
          themeMode: mode,
          localeCode: mode == ThemeMode.dark ? 'bn' : 'en',
          setupComplete: true,
        ),
      );
      final BusinessProfile reloaded = await profiles.load();
      expect(reloaded.themeMode, mode);
      expect(reloaded.localeCode, mode == ThemeMode.dark ? 'bn' : 'en');
    }
  });

  test('Workflow C/D/E: discounted taxed sale, expense, transfer guard, and '
      'PDF/CSV/XLSX export match visible report rows', () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');

    const BusinessProfile profile = BusinessProfile(
      name: 'ARVION Trading',
      currencySymbol: '৳',
      setupComplete: true,
    );
    await profiles.save(profile);

    final int cashId = await accounts.save(
      const Account(name: 'Cash', openingBalanceMinor: 500000),
    );
    final int bankId = await accounts.save(
      const Account(name: 'Bank', type: AccountType.bank),
    );

    final int customerId = await customers.save(
      const Party(name: 'Nadia Traders', phone: '01722222222'),
    );
    final int productId = await products.save(
      const Product(
        name: 'Miniket Rice 25kg',
        sku: 'RICE-25',
        purchasePriceMinor: 150000,
        salePriceMinor: 200000,
        openingStock: 10,
      ),
    );

    // Workflow C: Sale with line discount, 5% tax, document discount & partial payment.
    // Gross = 2 * 200000 = 400000; line discount = 20000 -> base 380000;
    // 5% tax (500 bps) = 19000; doc discount = 9000 -> total = 390000.
    final int saleId = await sales.create(
      SaleDraft(
        customerId: customerId,
        accountId: cashId,
        discountMinor: 9000,
        paidMinor: 190000,
        lines: <SaleLineDraft>[
          SaleLineDraft(
            productId: productId,
            description: 'Miniket Rice 25kg',
            quantity: 2,
            unitPriceMinor: 200000,
            unitCostMinor: 150000,
            discountMinor: 20000,
            taxRateBps: 500,
          ),
        ],
      ),
    );
    final Sale sale = (await sales.byId(saleId))!;
    expect(sale.totalMinor, 390000);
    expect(sale.paidMinor, 190000);
    expect(sale.dueMinor, 200000);
    expect(sale.status, 'partial');
    expect(await products.stockOf(productId), 8);
    expect(await customers.outstanding(customerId), 200000);

    // Overpayment beyond due is rejected.
    await expectLater(
      sales.addPayment(
        saleId: saleId,
        amountMinor: 250000,
        accountId: cashId,
        method: 'cash',
      ),
      throwsA(isA<AppException>()),
    );

    // Workflow D: Expense reduces cash account balance.
    final List<ExpenseCategory> cats = await expenses.categories();
    expect(cats, isNotEmpty);
    await expenses.save(
      Expense(
        categoryId: cats.first.id,
        accountId: cashId,
        amountMinor: 40000,
        date: DateTime.now(),
        payee: 'DESCO',
        note: 'Monthly electricity',
      ),
    );
    // Cash: 500000 opening + 190000 sale payment - 40000 expense = 650000.
    expect((await accounts.byId(cashId))!.balanceMinor, 650000);

    // Transfer guard rejects transfer exceeding balance, allows valid transfer.
    await expectLater(
      accounts.transfer(
        fromId: cashId,
        toId: bankId,
        amountMinor: 900000,
        date: DateTime.now(),
      ),
      throwsA(isA<AppException>()),
    );
    await accounts.transfer(
      fromId: cashId,
      toId: bankId,
      amountMinor: 150000,
      date: DateTime.now(),
      note: 'Bank deposit',
    );
    expect((await accounts.byId(cashId))!.balanceMinor, 500000);
    expect((await accounts.byId(bankId))!.balanceMinor, 150000);

    // Workflow E: Reports + PDF, CSV, XLSX exports.
    final DateTime now = DateTime.now();
    final ReportTable table = await reports.sales(
      from: now.subtract(const Duration(days: 1)),
      to: now.add(const Duration(days: 1)),
    );
    expect(table.rows, hasLength(1));
    expect(table.rows.first, contains(sale.invoiceNo));

    const ExportService exporter = ExportService();
    final Uint8List pdfBytes = await exporter.build(
      table,
      format: ExportFormat.pdf,
      profile: profile,
    );
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

    final Uint8List csvBytes = await exporter.build(
      table,
      format: ExportFormat.csv,
      profile: profile,
    );
    final String csvText = utf8.decode(csvBytes);
    expect(csvText, contains(sale.invoiceNo));
    expect(csvText, contains('Nadia Traders'));

    final Uint8List xlsxBytes = await exporter.build(
      table,
      format: ExportFormat.xlsx,
      profile: profile,
    );
    final Excel decoded = Excel.decodeBytes(xlsxBytes);
    expect(decoded.tables, isNotEmpty);
    final Sheet sheet = decoded.tables.values.first;
    final String allCells = sheet.rows
        .expand((List<Data?> r) => r)
        .map((Data? c) => c?.value?.toString() ?? '')
        .join(' ');
    expect(allCells, contains(sale.invoiceNo));
    expect(allCells, contains('Nadia Traders'));
  });
}
