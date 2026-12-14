import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

enum AccountType {
  cash,
  bank,
  mfs,
  other;

  static AccountType parse(String? value) {
    switch (value) {
      case 'bank':
        return AccountType.bank;
      case 'mfs':
        return AccountType.mfs;
      case 'other':
        return AccountType.other;
      default:
        return AccountType.cash;
    }
  }

  String get labelKey => 'common.$name';
}

@immutable
class Account {
  const Account({
    this.id,
    required this.name,
    this.type = AccountType.cash,
    this.accountNumber = '',
    this.openingBalanceMinor = 0,
    this.note = '',
    this.isActive = true,
    this.balanceMinor = 0,
  });

  final int? id;
  final String name;
  final AccountType type;
  final String accountNumber;
  final int openingBalanceMinor;
  final String note;
  final bool isActive;

  /// Opening balance plus every movement recorded against the account.
  final int balanceMinor;

  factory Account.fromMap(Map<String, Object?> map) => Account(
        id: map.intOrNull('id'),
        name: map.stringOf('name'),
        type: AccountType.parse(map.stringOrNull('type')),
        accountNumber: map.stringOf('account_number'),
        openingBalanceMinor: map.intOf('opening_balance_minor'),
        note: map.stringOf('note'),
        isActive: map.boolOf('is_active'),
        balanceMinor: map.intOf('balance_minor'),
      );
}

/// One row of an account ledger.
@immutable
class AccountEntry {
  const AccountEntry({
    required this.date,
    required this.description,
    required this.amountMinor,
    required this.isInflow,
    this.reference,
  });

  final DateTime date;
  final String description;
  final int amountMinor;
  final bool isInflow;
  final String? reference;

  int get signedMinor => isInflow ? amountMinor : -amountMinor;
}
