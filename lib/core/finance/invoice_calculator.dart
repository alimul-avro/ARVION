/// Centralised financial calculations.
///
/// Business rules (documented in docs/DATABASE_SCHEMA.md):
///  * every amount is an integer count of minor units;
///  * a line total is `round(quantity * unitPrice) - lineDiscount`;
///  * tax is computed per line on the discounted line base, using a basis-point
///    rate (500 bps = 5%) and rounded half-up to minor units;
///  * a document-level discount is applied *after* line tax and can never make
///    a document negative;
///  * profit for a sale line is `lineNet - round(quantity * unitCost)` where the
///    unit cost is the cost captured at the time of sale.
library;

class InvoiceLineInput {
  const InvoiceLineInput({
    required this.quantity,
    required this.unitPriceMinor,
    this.discountMinor = 0,
    this.taxRateBps = 0,
    this.unitCostMinor = 0,
  });

  /// Quantity may be fractional (e.g. 1.5 kg).
  final double quantity;
  final int unitPriceMinor;
  final int discountMinor;
  final int taxRateBps;
  final int unitCostMinor;
}

class InvoiceLineResult {
  const InvoiceLineResult({
    required this.grossMinor,
    required this.discountMinor,
    required this.netMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.costMinor,
  });

  /// quantity x unit price, before discount.
  final int grossMinor;
  final int discountMinor;

  /// gross - discount (the taxable base).
  final int netMinor;
  final int taxMinor;

  /// net + tax.
  final int totalMinor;
  final int costMinor;

  int get profitMinor => netMinor - costMinor;
}

class InvoiceTotals {
  const InvoiceTotals({
    required this.lines,
    required this.subtotalMinor,
    required this.lineDiscountMinor,
    required this.documentDiscountMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.costMinor,
  });

  final List<InvoiceLineResult> lines;

  /// Sum of gross line amounts.
  final int subtotalMinor;

  /// Sum of per-line discounts.
  final int lineDiscountMinor;
  final int documentDiscountMinor;
  final int taxMinor;

  /// Payable total (never negative).
  final int totalMinor;
  final int costMinor;

  int get profitMinor => (subtotalMinor - lineDiscountMinor) - costMinor;
}

abstract final class InvoiceCalculator {
  static InvoiceLineResult line(InvoiceLineInput input) {
    final int gross = _round(input.quantity * input.unitPriceMinor);
    final int discount = input.discountMinor.clamp(0, gross < 0 ? 0 : gross);
    final int net = gross - discount;
    final int tax = _round(net * input.taxRateBps / 10000);
    final int cost = _round(input.quantity * input.unitCostMinor);
    return InvoiceLineResult(
      grossMinor: gross,
      discountMinor: discount,
      netMinor: net,
      taxMinor: tax,
      totalMinor: net + tax,
      costMinor: cost,
    );
  }

  static InvoiceTotals document({
    required List<InvoiceLineInput> lines,
    int documentDiscountMinor = 0,
  }) {
    final List<InvoiceLineResult> results =
        lines.map(line).toList(growable: false);
    int subtotal = 0;
    int lineDiscount = 0;
    int tax = 0;
    int cost = 0;
    int lineTotals = 0;
    for (final InvoiceLineResult r in results) {
      subtotal += r.grossMinor;
      lineDiscount += r.discountMinor;
      tax += r.taxMinor;
      cost += r.costMinor;
      lineTotals += r.totalMinor;
    }
    final int docDiscount = documentDiscountMinor.clamp(0, lineTotals);
    return InvoiceTotals(
      lines: results,
      subtotalMinor: subtotal,
      lineDiscountMinor: lineDiscount,
      documentDiscountMinor: docDiscount,
      taxMinor: tax,
      totalMinor: lineTotals - docDiscount,
      costMinor: cost,
    );
  }

  /// Outstanding amount after one or more payments.
  static int dueMinor(int totalMinor, int paidMinor) {
    final int due = totalMinor - paidMinor;
    return due < 0 ? 0 : due;
  }

  /// Payment status: `paid`, `partial` or `unpaid`.
  static String statusFor(int totalMinor, int paidMinor) {
    if (paidMinor <= 0) return 'unpaid';
    if (paidMinor >= totalMinor) return 'paid';
    return 'partial';
  }

  /// Gross margin percentage (0-100), 0 when there is no revenue.
  static double marginPercent({required int revenueMinor, required int costMinor}) {
    if (revenueMinor <= 0) return 0;
    return ((revenueMinor - costMinor) / revenueMinor) * 100;
  }

  static int taxFromInclusive(int amountMinor, int rateBps) {
    if (rateBps <= 0) return 0;
    return _round(amountMinor * rateBps / (10000 + rateBps));
  }

  static int _round(num value) {
    if (value.isNaN) return 0;
    return value < 0 ? -(-value).round() : value.round();
  }
}
