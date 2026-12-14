import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

class PurchaseLineDraft {
  PurchaseLineDraft({
    this.productId,
    this.description = '',
    this.quantity = 1,
    this.unitPriceMinor = 0,
    this.discountMinor = 0,
    this.taxRateBps = 0,
  });

  int? productId;
  String description;
  double quantity;
  int unitPriceMinor;
  int discountMinor;
  int taxRateBps;

  int get grossMinor => (quantity * unitPriceMinor).round();
}

class PurchaseDraft {
  PurchaseDraft({
    this.supplierId,
    DateTime? date,
    List<PurchaseLineDraft>? lines,
    this.discountMinor = 0,
    this.paidMinor = 0,
    this.accountId,
    this.note = '',
  })  : date = date ?? DateTime.now(),
        lines = lines ?? <PurchaseLineDraft>[];

  int? supplierId;
  DateTime date;
  List<PurchaseLineDraft> lines;
  int discountMinor;
  int paidMinor;
  int? accountId;
  String note;
}

@immutable
class PurchaseItem {
  const PurchaseItem({
    required this.id,
    this.productId,
    required this.description,
    required this.quantity,
    required this.unitPriceMinor,
    required this.discountMinor,
    required this.taxRateBps,
    required this.lineTotalMinor,
  });

  final int id;
  final int? productId;
  final String description;
  final double quantity;
  final int unitPriceMinor;
  final int discountMinor;
  final int taxRateBps;
  final int lineTotalMinor;

  factory PurchaseItem.fromMap(Map<String, Object?> map) => PurchaseItem(
        id: map.intOf('id'),
        productId: map.intOrNull('product_id'),
        description: map.stringOf('description'),
        quantity: map.doubleOf('quantity'),
        unitPriceMinor: map.intOf('unit_price_minor'),
        discountMinor: map.intOf('discount_minor'),
        taxRateBps: map.intOf('tax_rate_bps'),
        lineTotalMinor: map.intOf('line_total_minor'),
      );
}

@immutable
class Purchase {
  const Purchase({
    required this.id,
    required this.billNo,
    this.supplierId,
    this.supplierName,
    required this.date,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.paidMinor,
    required this.dueMinor,
    required this.status,
    this.note = '',
    this.items = const <PurchaseItem>[],
  });

  final int id;
  final String billNo;
  final int? supplierId;
  final String? supplierName;
  final DateTime date;
  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;
  final int paidMinor;
  final int dueMinor;
  final String status;
  final String note;
  final List<PurchaseItem> items;

  factory Purchase.fromMap(Map<String, Object?> map) => Purchase(
        id: map.intOf('id'),
        billNo: map.stringOf('bill_no'),
        supplierId: map.intOrNull('supplier_id'),
        supplierName: map.stringOrNull('supplier_name'),
        date: DateTime.fromMillisecondsSinceEpoch(map.intOf('occurred_at')),
        subtotalMinor: map.intOf('subtotal_minor'),
        discountMinor: map.intOf('discount_minor'),
        taxMinor: map.intOf('tax_minor'),
        totalMinor: map.intOf('total_minor'),
        paidMinor: map.intOf('paid_minor'),
        dueMinor: map.intOf('due_minor'),
        status: map.stringOf('status', fallback: 'unpaid'),
        note: map.stringOf('note'),
      );

  Purchase copyWith({List<PurchaseItem>? items}) => Purchase(
        id: id,
        billNo: billNo,
        supplierId: supplierId,
        supplierName: supplierName,
        date: date,
        subtotalMinor: subtotalMinor,
        discountMinor: discountMinor,
        taxMinor: taxMinor,
        totalMinor: totalMinor,
        paidMinor: paidMinor,
        dueMinor: dueMinor,
        status: status,
        note: note,
        items: items ?? this.items,
      );
}
