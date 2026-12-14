import 'package:flutter/widgets.dart';

import '../localization/app_localizations.dart';

/// Domain-level failure with a stable [code] so the UI can localise the message.
class AppException implements Exception {
  const AppException(this.code, {this.details});

  final String code;
  final String? details;

  @override
  String toString() => 'AppException($code)${details == null ? '' : ': $details'}';
}

/// Codes used across the domain layer.
abstract final class ErrorCodes {
  static const String insufficientStock = 'insufficientStock';
  static const String duplicateSku = 'duplicateSku';
  static const String hasTransactions = 'hasTransactions';
  static const String required = 'required';
  static const String amount = 'amount';
  static const String quantity = 'quantity';
  static const String positive = 'positive';
  static const String sameAccount = 'sameAccount';
  static const String insufficientFunds = 'insufficientFunds';
  static const String notFound = 'notFound';
  static const String invalidBackup = 'invalidBackup';
  static const String database = 'database';
}

/// Turns any thrown object into a localised, user-facing string.
String describeError(BuildContext context, Object error) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  if (error is AppException) {
    switch (error.code) {
      case ErrorCodes.insufficientStock:
        return l10n.t('errors.insufficientStock');
      case ErrorCodes.duplicateSku:
        return l10n.t('errors.duplicateSku');
      case ErrorCodes.hasTransactions:
        return l10n.t('errors.hasTransactions');
      case ErrorCodes.required:
        return l10n.t('errors.required');
      case ErrorCodes.amount:
        return l10n.t('errors.amount');
      case ErrorCodes.quantity:
        return l10n.t('errors.quantity');
      case ErrorCodes.positive:
        return l10n.t('errors.positive');
      case ErrorCodes.sameAccount:
        return l10n.t('accounts.sameAccount');
      case ErrorCodes.insufficientFunds:
        return l10n.t('accounts.insufficient');
      case ErrorCodes.invalidBackup:
        return l10n.t('backup.invalid');
      case ErrorCodes.notFound:
        return l10n.t('errors.invoiceMissing');
      case ErrorCodes.database:
        return l10n.t('errors.database');
      default:
        return error.details ?? l10n.t('errors.generic');
    }
  }
  return l10n.t('errors.generic');
}
