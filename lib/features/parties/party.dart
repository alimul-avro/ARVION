import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

/// Customers and suppliers share a shape; the table differs.
enum PartyKind {
  customer,
  supplier;

  String get table => this == PartyKind.customer ? 'customers' : 'suppliers';

  /// Value stored in `payments.party_type`.
  String get partyType => name;

  bool get isCustomer => this == PartyKind.customer;
}

@immutable
class Party {
  const Party({
    this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.address = '',
    this.note = '',
    this.openingBalanceMinor = 0,
    this.isActive = true,
    this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final String note;
  final int openingBalanceMinor;
  final bool isActive;
  final DateTime? createdAt;

  Party copyWith({
    int? id,
    String? name,
    String? phone,
    String? email,
    String? address,
    String? note,
    int? openingBalanceMinor,
    bool? isActive,
  }) {
    return Party(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      note: note ?? this.note,
      openingBalanceMinor: openingBalanceMinor ?? this.openingBalanceMinor,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  factory Party.fromMap(Map<String, Object?> map) {
    return Party(
      id: map.intOrNull('id'),
      name: map.stringOf('name'),
      phone: map.stringOf('phone'),
      email: map.stringOf('email'),
      address: map.stringOf('address'),
      note: map.stringOf('note'),
      openingBalanceMinor: map.intOf('opening_balance_minor'),
      isActive: map.boolOf('is_active'),
      createdAt: map['created_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map.intOf('created_at')),
    );
  }
}

/// A party plus its derived outstanding balance (one SQL round trip per list).
@immutable
class PartyWithBalance {
  const PartyWithBalance({required this.party, required this.balanceMinor});

  final Party party;
  final int balanceMinor;
}

/// Aggregated figures for a party's detail screen.
@immutable
class PartySummary {
  const PartySummary({
    this.invoiceCount = 0,
    this.totalBusinessMinor = 0,
    this.outstandingMinor = 0,
    this.paidMinor = 0,
    this.lastActivity,
  });

  final int invoiceCount;
  final int totalBusinessMinor;
  final int outstandingMinor;
  final int paidMinor;
  final DateTime? lastActivity;

  static const PartySummary empty = PartySummary();
}

/// One line of a customer/supplier statement.
@immutable
class StatementEntry {
  const StatementEntry({
    required this.date,
    required this.description,
    this.debitMinor = 0,
    this.creditMinor = 0,
    this.reference,
  });

  final DateTime date;
  final String description;
  final int debitMinor;
  final int creditMinor;
  final String? reference;
}
