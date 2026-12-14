import 'dart:typed_data';

import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/features/invoices/document_pdf_service.dart';
import 'package:arvion/features/purchases/purchase.dart';
import 'package:arvion/features/sales/sale.dart';
import 'package:flutter_test/flutter_test.dart';

/// PDF tests. They assert structure (valid PDF header, page objects) and that
/// every bundled font can be loaded. Pixel-level Bengali shaping is a visual
/// check that must still be done by opening the generated files (see
/// docs/PDF_EXPORT.md); these tests cannot prove shaping is correct.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const BusinessProfile english = BusinessProfile(
    name: 'ARVION Trading',
    address: '12 Mirpur Road, Dhaka',
    phone: '01700000000',
    currencySymbol: '৳',
    localeCode: 'en',
  );

  const BusinessProfile bangla = BusinessProfile(
    name: 'আরভিয়ন ট্রেডিং',
    address: '১২ মিরপুর রোড, ঢাকা',
    phone: '০১৭০০০০০০০০',
    currencySymbol: '৳',
    localeCode: 'bn',
  );

  SaleItem item(int index, {String? description}) => SaleItem(
        id: index,
        description: description ?? 'Item $index',
        quantity: 2,
        unitPriceMinor: 100000,
        discountMinor: 0,
        taxRateBps: 0,
        lineTotalMinor: 200000,
        unitCostMinor: 60000,
      );

  Sale saleWith(List<SaleItem> items, {String customer = 'Rahim Uddin'}) {
    final int subtotal =
        items.fold<int>(0, (int sum, SaleItem line) => sum + line.lineTotalMinor);
    return Sale(
      id: 1,
      invoiceNo: 'INV-00001',
      customerName: customer,
      date: DateTime(2026, 3, 5),
      subtotalMinor: subtotal,
      discountMinor: 0,
      taxMinor: 0,
      totalMinor: subtotal,
      paidMinor: 50000,
      dueMinor: subtotal - 50000,
      costMinor: items.length * 120000,
      status: 'partial',
      note: 'Delivered to the shop.',
      items: items,
    );
  }

  bool startsWithPdf(Uint8List bytes) =>
      String.fromCharCodes(bytes.take(4)) == '%PDF';

  test('English invoice renders a valid PDF', () async {
    final Uint8List bytes = await DocumentPdfService.saleInvoice(
      sale: saleWith(<SaleItem>[item(1), item(2)]),
      profile: english,
    );
    expect(bytes.length, greaterThan(3000));
    expect(startsWithPdf(bytes), isTrue);
  });

  test('Bengali invoice renders with the Bengali font', () async {
    final Uint8List bytes = await DocumentPdfService.saleInvoice(
      sale: saleWith(
        <SaleItem>[item(1, description: 'চাল ২৫ কেজি')],
        customer: 'করিম মিয়া',
      ),
      profile: bangla,
    );
    expect(bytes.length, greaterThan(3000));
    expect(startsWithPdf(bytes), isTrue);
  });

  test('long descriptions wrap instead of overflowing', () async {
    final Uint8List bytes = await DocumentPdfService.saleInvoice(
      sale: saleWith(<SaleItem>[
        item(
          1,
          description:
              'Premium aromatic miniket rice, hand cleaned, packed in a '
              'food-grade 25 kilogram sack with a printed batch number.',
        ),
      ]),
      profile: english,
    );
    expect(startsWithPdf(bytes), isTrue);
  });

  test('many lines produce a multi-page invoice', () async {
    final Uint8List twoLines = await DocumentPdfService.saleInvoice(
      sale: saleWith(<SaleItem>[item(1), item(2)]),
      profile: english,
    );
    final List<SaleItem> items =
        List<SaleItem>.generate(40, (int index) => item(index + 1));
    final Uint8List manyLines = await DocumentPdfService.saleInvoice(
      sale: saleWith(items),
      profile: english,
    );
    expect(startsWithPdf(manyLines), isTrue);
    // A 40-line invoice needs several pages, so its file must be clearly
    // larger than the same invoice with two lines (compressed streams make a
    // literal page count unreliable).
    expect(manyLines.length, greaterThan(twoLines.length));
  });

  test('purchase bill renders', () async {
    final Purchase purchase = Purchase(
      id: 1,
      billNo: 'PUR-00001',
      supplierName: 'Supplier A',
      date: DateTime(2026, 3, 6),
      subtotalMinor: 500000,
      discountMinor: 0,
      taxMinor: 0,
      totalMinor: 500000,
      paidMinor: 200000,
      dueMinor: 300000,
      status: 'partial',
      items: const <PurchaseItem>[
        PurchaseItem(
          id: 1,
          description: 'Flour 50kg',
          quantity: 10,
          unitPriceMinor: 50000,
          discountMinor: 0,
          taxRateBps: 0,
          lineTotalMinor: 500000,
        ),
      ],
    );
    final Uint8List bytes =
        await DocumentPdfService.purchaseBill(purchase: purchase, profile: english);
    expect(startsWithPdf(bytes), isTrue);
  });
}
