import 'dart:io';
import 'dart:math';

import 'package:arvion/core/local_sync/local_sync.dart';
import 'package:arvion/core/local_sync/local_sync_widgets.dart';
import 'package:arvion/core/database/arvion_sync.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:arvion/core/services/session.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Device {
  _Device(this.phone, int port)
      : session = AppSession.forTesting(root: Directory.systemTemp.createTempSync('arvion_sync')) {
    sync = arvionSync(session, testNetwork: true, isPhone: phone, port: port);
  }

  final bool phone;
  final AppSession session;
  late final LocalSync sync;
  late final ProfileRepository profiles = ProfileRepository(session.database);
  late final AccountRepository accounts = AccountRepository(session.database);
  late final PartyRepository customers = PartyRepository(session.database, PartyKind.customer);
  late final PartyRepository suppliers = PartyRepository(session.database, PartyKind.supplier);
  late final ProductRepository products = ProductRepository(session.database);
  late final PaymentsRepository payments = PaymentsRepository(session.database);
  late final SalesRepository sales = SalesRepository(session.database, profiles, accounts);
  late final PurchasesRepository purchases = PurchasesRepository(session.database, profiles, accounts);

  Future<int> count(String table) => session.database.scalarInt('SELECT COUNT(*) AS value FROM $table');

  /// The same on both devices once everything has arrived.
  Future<int> versions() => session.database.scalarInt('SELECT SUM(updated) AS value FROM sync_rows');

  Future<void> onboard(String name, {String locale = 'en'}) async {
    await accounts.save(const Account(name: 'Cash'));
    await profiles.save(
      BusinessProfile(name: name, localeCode: locale, setupComplete: true, pinHash: 'hash of $name', pinSalt: 's'),
    );
  }

  Future<int> sell(int product, {int? customer, int paid = 0, double quantity = 1}) => sales.create(
        SaleDraft(
          customerId: customer,
          paidMinor: paid,
          lines: <SaleLineDraft>[
            SaleLineDraft(productId: product, description: 'Tea', quantity: quantity, unitPriceMinor: 1000),
          ],
        ),
      );

  Future<void> close() async {
    sync.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await session.close();
    await _delete(session.rootDirectory);
  }
}

Future<void> _until(Future<bool> Function() ok) async {
  final DateTime end = DateTime.now().add(const Duration(seconds: 12));
  while (!await ok()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Windows can keep a file that sync just wrote busy for a moment.
Future<void> _delete(Directory dir) async {
  final DateTime end = DateTime.now().add(const Duration(seconds: 10));
  while (true) {
    try {
      return dir.deleteSync(recursive: true);
    } on FileSystemException {
      if (DateTime.now().isAfter(end)) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

/// Free for TCP and UDP. Windows keeps whole ranges of ports for itself, for each of the two apart.
Future<int> _freePort() async {
  for (int wanted = 0;; wanted = 20000 + Random().nextInt(20000)) {
    int port = wanted;
    try {
      final ServerSocket tcp = await ServerSocket.bind('127.0.0.1', wanted);
      port = tcp.port;
      await tcp.close();
      (await RawDatagramSocket.bind('127.0.0.1', port, reuseAddress: false)).close();
      return port;
    } on SocketException catch (e) {
      debugPrint('Port $port is not free: ${e.osError}');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Device pc, phone;
  setUp(() async {
    final int port = await _freePort();
    pc = _Device(false, port);
    phone = _Device(true, port);
  });
  tearDown(() async {
    await phone.close();
    await pc.close();
  });

  Future<void> connect() async {
    await pc.sync.setOn(true);
    await phone.sync.setOn(true);
    pc.sync.onAsk = (ask) => ask.allow();
    await pc.sync.setOpen(true);
    await phone.sync.look();
    await phone.sync.connect(phone.sync.nearby.single, (_) async => true);
  }

  test('two devices of one shop end with the same books', () async {
    await pc.onboard('Shop');
    await phone.onboard('Phone shop', locale: 'bn');
    final int tea = await pc.products.save(const Product(name: 'Tea', openingStock: 10, salePriceMinor: 1000));
    final int rice = await phone.products.save(const Product(name: 'Rice', openingStock: 5, salePriceMinor: 1000));
    final int karim = await pc.customers.save(const Party(name: 'Karim'));
    await pc.sell(tea, customer: karim, paid: 300);
    await phone.sell(rice, paid: 1000); // Without a customer.
    await connect();
    for (final _Device d in <_Device>[pc, phone]) {
      await _until(() async => await d.count('sales') == 2 && await d.count('payments') == 2);
      expect(await d.count('accounts'), 1);
      expect(await d.count('units'), 6);
      expect(await d.count('stock_movements'), 4);
      final List<Sale> sales = await d.sales.list();
      expect(sales.map((Sale s) => s.invoiceNo).toSet(), <String>{'INV-00001', 'INV-00001-2'});
      expect(sales.map((Sale s) => s.dueMinor).toSet(), <int>{700, 0});
      final Product t = (await d.products.search(query: 'Tea')).single;
      expect(await d.products.stockOf(t.id!), 9);
      expect((await d.accounts.defaultAccount())!.balanceMinor, 1300);
    }
    final BusinessProfile mine = await phone.profiles.load();
    expect(<Object?>[mine.name, mine.localeCode, mine.pinHash], <Object?>['Shop', 'bn', 'hash of Phone shop']);
    // The next invoice has a number that no device used.
    await phone.sell((await phone.products.search(query: 'Tea')).single.id!);
    await _until(() async => await pc.count('sales') == 3);
    expect((await pc.sales.list()).map((Sale s) => s.invoiceNo), contains('INV-00002'));
  });

  test('payments that two devices took apart count together', () async {
    await pc.onboard('Shop');
    await phone.onboard('Shop');
    final int tea = await pc.products.save(const Product(name: 'Tea', openingStock: 10));
    final int sale = await pc.sell(tea, customer: await pc.customers.save(const Party(name: 'Karim')));
    final int bill = await pc.purchases.create(
      PurchaseDraft(
        supplierId: await pc.suppliers.save(const Party(name: 'Mill')),
        lines: <PurchaseLineDraft>[
          PurchaseLineDraft(productId: tea, description: 'Tea', quantity: 2, unitPriceMinor: 500),
        ],
      ),
    );
    await connect();
    await _until(() async => await phone.count('purchase_items') == 1 && await phone.count('sale_items') == 1);
    await phone.sync.setOn(false);
    final int there = (await phone.sales.list()).single.id, cash = (await phone.accounts.defaultAccount())!.id!;
    final int cashPc = (await pc.accounts.defaultAccount())!.id!;
    await phone.sales.addPayment(saleId: there, amountMinor: 200, accountId: cash);
    await pc.sales.addPayment(saleId: sale, amountMinor: 300, accountId: cashPc);
    await pc.purchases.addPayment(purchaseId: bill, amountMinor: 1000, accountId: cashPc);
    await phone.sync.setOn(true);
    for (final _Device d in <_Device>[pc, phone]) {
      await _until(() async => (await d.sales.list()).single.paidMinor == 500);
      final Sale s = (await d.sales.list()).single;
      expect(<Object>[s.dueMinor, s.status], <Object>[500, 'partial']);
      await _until(() async => (await d.purchases.list()).single.status == 'paid');
    }
    // Deleting an invoice takes its payments and stock with it on both.
    await phone.sales.delete(there);
    await _until(() async => await pc.count('sales') == 0 && await pc.count('payments') == 1);
    expect(await pc.products.stockOf(tea), 12);
  });

  test('a restored backup stops sync', () async {
    await connect();
    await phone.onboard('Shop');
    await _until(() async => await pc.count('business_profile') == 1);
    // The first exchange goes both ways. Rows that still come in would count the number up again.
    await _until(() async => await phone.versions() == await pc.versions());
    await phone.session.database.customStatement('UPDATE sync_state SET v=0');
    await _until(() async => phone.sync.replaced && !phone.sync.on);
  });

  test('a phone stays connected in the background and tells what arrived', () async {
    await pc.onboard('Shop');
    await phone.onboard('Shop');
    await connect();
    await Future<void>.delayed(const Duration(seconds: 2));
    phone.sync.news.value = null;
    phone.sync.didChangeAppLifecycleState(AppLifecycleState.paused);
    await pc.customers.save(const Party(name: 'Karim'));
    await _until(() async => phone.sync.news.value != null);
    expect(phone.sync.news.value, (from: pc.sync.deviceName, count: 1));
    expect(await phone.count('customers'), 1);
  });

  testWidgets('the section fits a narrow phone', (WidgetTester t) async {
    t.view.physicalSize = const Size(340, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: SingleChildScrollView(child: LocalSyncSettings(phone.sync, bengali: true)))),
    );
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(t.takeException(), isNull);
  });
}
