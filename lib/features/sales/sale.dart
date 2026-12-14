import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

/// One editable invoice line before it is saved.
class SaleLineDraft {
  SaleLineDraft({
    this.productId,
    this.description = '',
    this.quantity = 1,
    this.unitPriceMinor = 0,
    this.discountMinor = 0,
    this.taxRateBps = 0,
    this.unitCostMinor = 0,
  });

  int? productId;
  String description;
  double quantity;
  int unitPriceMinor;
  int discountMinor;
  int taxRateBps;
  int unitCostMinor;

  int get grossMinor => (quantity * unitPriceMinor).round();
}

class SaleDraft {
  SaleDraft({
    this.customerId,
    DateTime? date,
    List<SaleLineDraft>? lines,
    this.discountMinor = 0,
    this.paidMinor = 0,
    this.accountId,
    this.note = '',
  })  : date = date ?? DateTime.now(),
        lines = lines ?? <SaleLineDraft>[];

  int? customerId;
  DateTime date;
  List<SaleLineDraft> lines;
  int discountMinor;
  int paidMinor;
  int? accountId;
  String note;
}

@immutable
class SaleItem {
  const SaleItem({
    required this.id,
    this.productId,
    required this.description,
    required this.quantity,
    required this.unitPriceMinor,
    required this.discountMinor,
    required this.taxRateBps,
    required this.lineTotalMinor,
    required this.unitCostMinor,
  });

  final int id;
  final int? productId;
  final String description;
  final double quantity;
  final int unitPriceMinor;
  final int discountMinor;
  final int taxRateBps;
  final int lineTotalMinor;
  final int unitCostMinor;

  factory SaleItem.fromMap(Map<String, Object?> map) => SaleItem(
        id: map.intOf('id'),
        productId: map.intOrNull('product_id'),
        description: map.stringOf('description'),
        quantity: map.doubleOf('quantity'),
        unitPriceMinor: map.intOf('unit_price_minor'),
        discountMinor: map.intOf('discount_minor'),
        taxRateBps: map.intOf('tax_rate_bps'),
        lineTotalMinor: map.intOf('line_total_minor'),
        unitCostMinor: map.intOf('unit_cost_minor'),
      );
}

@immutable
class Sale {
  const Sale({
    required this.id,
    required this.invoiceNo,
    this.customerId,
    this.customerName,
    required this.date,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.paidMinor,
    required this.dueMinor,
    required this.costMinor,
    required this.status,
    this.note = '',
    this.items = const <SaleItem>[],
  });

  final int id;
  final String invoiceNo;
  final int? customerId;
  final String? customerName;
  final DateTime date;
  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;
  final int paidMinor;
  final int dueMinor;
  final int costMinor;
  final String status;
  final String note;
  final List<SaleItem> items;

  int get profitMinor => (subtotalMinor - discountMinor) - costMinor;

  factory Sale.fromMap(Map<String, Object?> map) => Sale(
        id: map.intOf('id'),
        invoiceNo: map.stringOf('invoice_no'),
        customerId: map.intOrNull('customer_id'),
        customerName: map.stringOrNull('customer_name'),
        date: DateTime.fromMillisecondsSinceEpoch(map.intOf('occurred_at')),
        subtotalMinor: map.intOf('subtotal_minor'),
        discountMinor: map.intOf('discount_minor'),
        taxMinor: map.intOf('tax_minor'),
        totalMinor: map.intOf('total_minor'),
        paidMinor: map.intOf('paid_minor'),
        dueMinor: map.intOf('due_minor'),
        costMinor: map.intOf('cost_minor'),
        status: map.stringOf('status', fallback: 'unpaid'),
        note: map.stringOf('note'),
      );

  Sale copyWith({List<SaleItem>? items}) => Sale(
        id: id,
        invoiceNo: invoiceNo,
        customerId: customerId,
        customerName: customerName,
        date: date,
        subtotalMinor: subtotalMinor,
        discountMinor: discountMinor,
        taxMinor: taxMinor,
        totalMinor: totalMinor,
        paidMinor: paidMinor,
        dueMinor: dueMinor,
        costMinor: costMinor,
        status: status,
        note: note,
        items: items ?? this.items,
      );
}
