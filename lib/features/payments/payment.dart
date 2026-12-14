import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

@immutable
class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.partyType,
    required this.partyId,
    this.partyName,
    this.saleId,
    this.purchaseId,
    required this.accountId,
    this.accountName,
    required this.amountMinor,
    required this.date,
    this.method = '',
    this.reference = '',
    this.note = '',
  });

  final int id;
  final String partyType;
  final int partyId;
  final String? partyName;
  final int? saleId;
  final int? purchaseId;
  final int accountId;
  final String? accountName;
  final int amountMinor;
  final DateTime date;
  final String method;
  final String reference;
  final String note;

  bool get isInflow => partyType == 'customer';

  bool get isAllocated => saleId != null || purchaseId != null;

  factory PaymentRecord.fromMap(Map<String, Object?> map) => PaymentRecord(
        id: map.intOf('id'),
        partyType: map.stringOf('party_type', fallback: 'customer'),
        partyId: map.intOf('party_id'),
        partyName: map.stringOrNull('party_name'),
        saleId: map.intOrNull('sale_id'),
        purchaseId: map.intOrNull('purchase_id'),
        accountId: map.intOf('account_id'),
        accountName: map.stringOrNull('account_name'),
        amountMinor: map.intOf('amount_minor'),
        date: DateTime.fromMillisecondsSinceEpoch(map.intOf('occurred_at')),
        method: map.stringOf('method'),
        reference: map.stringOf('reference'),
        note: map.stringOf('note'),
      );
}
