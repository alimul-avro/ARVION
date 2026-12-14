import 'package:arvion/core/finance/invoice_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InvoiceCalculator.line', () {
    test('multiplies quantity by unit price', () {
      final InvoiceLineResult line = InvoiceCalculator.line(
        const InvoiceLineInput(quantity: 3, unitPriceMinor: 1250),
      );
      expect(line.grossMinor, 3750);
      expect(line.netMinor, 3750);
      expect(line.taxMinor, 0);
      expect(line.totalMinor, 3750);
    });

    test('supports fractional quantities', () {
      final InvoiceLineResult line = InvoiceCalculator.line(
        const InvoiceLineInput(quantity: 1.5, unitPriceMinor: 999),
      );
      // 1.5 x 999 = 1498.5 -> 1499 (half up)
      expect(line.grossMinor, 1499);
    });

    test('subtracts the line discount before tax', () {
      final InvoiceLineResult line = InvoiceCalculator.line(
        const InvoiceLineInput(
          quantity: 2,
          unitPriceMinor: 10000,
          discountMinor: 500,
          taxRateBps: 500,
        ),
      );
      expect(line.grossMinor, 20000);
      expect(line.netMinor, 19500);
      expect(line.taxMinor, 975); // 5% of 195.00
      expect(line.totalMinor, 20475);
    });

    test('never lets a line discount push the net below zero', () {
      final InvoiceLineResult line = InvoiceCalculator.line(
        const InvoiceLineInput(
          quantity: 1,
          unitPriceMinor: 1000,
          discountMinor: 5000,
        ),
      );
      expect(line.netMinor, 0);
      expect(line.totalMinor, 0);
    });

    test('cost and profit come from the captured unit cost', () {
      final InvoiceLineResult line = InvoiceCalculator.line(
        const InvoiceLineInput(
          quantity: 4,
          unitPriceMinor: 5000,
          unitCostMinor: 3000,
        ),
      );
      expect(line.costMinor, 12000);
      expect(line.profitMinor, 8000);
    });
  });

  group('InvoiceCalculator.document', () {
    InvoiceTotals build({int documentDiscountMinor = 0}) =>
        InvoiceCalculator.document(
          lines: const <InvoiceLineInput>[
            InvoiceLineInput(quantity: 2, unitPriceMinor: 10000),
            InvoiceLineInput(quantity: 1, unitPriceMinor: 5000, discountMinor: 500),
          ],
          documentDiscountMinor: documentDiscountMinor,
        );

    test('totals every line and adds tax', () {
      final InvoiceTotals totals = InvoiceCalculator.document(
        lines: const <InvoiceLineInput>[
          InvoiceLineInput(quantity: 1, unitPriceMinor: 10000, taxRateBps: 1000),
          InvoiceLineInput(quantity: 2, unitPriceMinor: 2500, taxRateBps: 1000),
        ],
      );
      expect(totals.subtotalMinor, 15000);
      expect(totals.taxMinor, 1500);
      expect(totals.totalMinor, 16500);
    });

    test('applies the document discount after tax', () {
      final InvoiceTotals totals = build(documentDiscountMinor: 1000);
      expect(totals.subtotalMinor, 25000);
      expect(totals.lineDiscountMinor, 500);
      expect(totals.totalMinor, 23500);
    });

    test('clamps the total at zero for an oversized discount', () {
      final InvoiceTotals totals = build(documentDiscountMinor: 999999);
      expect(totals.totalMinor, 0);
    });

    test('aggregates cost for profit reporting', () {
      final InvoiceTotals totals = InvoiceCalculator.document(
        lines: const <InvoiceLineInput>[
          InvoiceLineInput(
            quantity: 2,
            unitPriceMinor: 10000,
            unitCostMinor: 6000,
          ),
        ],
      );
      expect(totals.costMinor, 12000);
      expect(totals.profitMinor, 8000);
    });
  });

  group('due amounts and status', () {
    test('due is the unpaid remainder and never negative', () {
      expect(InvoiceCalculator.dueMinor(22000, 10000), 12000);
      expect(InvoiceCalculator.dueMinor(1000, 0), 1000);
      expect(InvoiceCalculator.dueMinor(1000, 1000), 0);
      expect(InvoiceCalculator.dueMinor(1000, 1500), 0);
    });

    test('status follows paid vs total', () {
      expect(InvoiceCalculator.statusFor(1000, 0), 'unpaid');
      expect(InvoiceCalculator.statusFor(1000, 400), 'partial');
      expect(InvoiceCalculator.statusFor(1000, 1000), 'paid');
      expect(InvoiceCalculator.statusFor(0, 0), 'unpaid');
      expect(InvoiceCalculator.statusFor(0, 100), 'paid');
    });
  });
}
