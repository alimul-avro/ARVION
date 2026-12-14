import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

@immutable
class ExpenseCategory {
  const ExpenseCategory({this.id, required this.name});

  final int? id;
  final String name;

  factory ExpenseCategory.fromMap(Map<String, Object?> map) =>
      ExpenseCategory(id: map.intOrNull('id'), name: map.stringOf('name'));
}

@immutable
class Expense {
  const Expense({
    this.id,
    this.categoryId,
    this.categoryName,
    required this.accountId,
    this.accountName,
    required this.amountMinor,
    required this.date,
    this.payee = '',
    this.note = '',
    this.attachmentPath,
  });

  final int? id;
  final int? categoryId;
  final String? categoryName;
  final int accountId;
  final String? accountName;
  final int amountMinor;
  final DateTime date;
  final String payee;
  final String note;
  final String? attachmentPath;

  factory Expense.fromMap(Map<String, Object?> map) => Expense(
        id: map.intOrNull('id'),
        categoryId: map.intOrNull('category_id'),
        categoryName: map.stringOrNull('category_name'),
        accountId: map.intOf('account_id'),
        accountName: map.stringOrNull('account_name'),
        amountMinor: map.intOf('amount_minor'),
        date: DateTime.fromMillisecondsSinceEpoch(map.intOf('occurred_at')),
        payee: map.stringOf('payee'),
        note: map.stringOf('note'),
        attachmentPath: map.stringOrNull('attachment_path'),
      );
}
