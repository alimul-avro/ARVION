import 'package:flutter/material.dart';

/// Business identity + the user's persisted preferences.
///
/// A single row (`id = 1`) holds both, which keeps the settings screen and the
/// theme controller reading exactly one record.
@immutable
class BusinessProfile {
  const BusinessProfile({
    this.name = '',
    this.ownerName = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.taxId = '',
    this.logoPath,
    this.currencyCode = 'BDT',
    this.currencySymbol = '৳',
    this.currencyDecimals = 2,
    this.localeCode = 'en',
    this.themeMode = ThemeMode.system,
    this.invoicePrefix = 'INV-',
    this.purchasePrefix = 'PUR-',
    this.paymentPrefix = 'PAY-',
    this.expensePrefix = 'EXP-',
    this.invoiceFooter = '',
    this.invoiceTerms = '',
    this.setupComplete = false,
    this.pinHash,
    this.pinSalt,
    this.lastBackupAt,
  });

  final String name;
  final String ownerName;
  final String address;
  final String phone;
  final String email;
  final String website;
  final String taxId;
  final String? logoPath;
  final String currencyCode;
  final String currencySymbol;
  final int currencyDecimals;
  final String localeCode;
  final ThemeMode themeMode;
  final String invoicePrefix;
  final String purchasePrefix;
  final String paymentPrefix;
  final String expensePrefix;
  final String invoiceFooter;
  final String invoiceTerms;
  final bool setupComplete;
  final String? pinHash;
  final String? pinSalt;
  final DateTime? lastBackupAt;

  bool get hasPin => (pinHash ?? '').isNotEmpty && (pinSalt ?? '').isNotEmpty;

  bool get isBangla => localeCode == 'bn';

  Locale get locale => Locale(localeCode);

  String get displayName => name.isEmpty ? 'ARVION' : name;

  BusinessProfile copyWith({
    String? name,
    String? ownerName,
    String? address,
    String? phone,
    String? email,
    String? website,
    String? taxId,
    String? logoPath,
    String? currencyCode,
    String? currencySymbol,
    int? currencyDecimals,
    String? localeCode,
    ThemeMode? themeMode,
    String? invoicePrefix,
    String? purchasePrefix,
    String? paymentPrefix,
    String? expensePrefix,
    String? invoiceFooter,
    String? invoiceTerms,
    bool? setupComplete,
    String? pinHash,
    String? pinSalt,
    DateTime? lastBackupAt,
    bool clearPin = false,
  }) {
    return BusinessProfile(
      name: name ?? this.name,
      ownerName: ownerName ?? this.ownerName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      taxId: taxId ?? this.taxId,
      logoPath: logoPath ?? this.logoPath,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      currencyDecimals: currencyDecimals ?? this.currencyDecimals,
      localeCode: localeCode ?? this.localeCode,
      themeMode: themeMode ?? this.themeMode,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      purchasePrefix: purchasePrefix ?? this.purchasePrefix,
      paymentPrefix: paymentPrefix ?? this.paymentPrefix,
      expensePrefix: expensePrefix ?? this.expensePrefix,
      invoiceFooter: invoiceFooter ?? this.invoiceFooter,
      invoiceTerms: invoiceTerms ?? this.invoiceTerms,
      setupComplete: setupComplete ?? this.setupComplete,
      pinHash: clearPin ? null : (pinHash ?? this.pinHash),
      pinSalt: clearPin ? null : (pinSalt ?? this.pinSalt),
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    );
  }

  static ThemeMode themeModeFromName(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String themeModeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  factory BusinessProfile.fromMap(Map<String, Object?> map) {
    return BusinessProfile(
      name: (map['name'] as String?) ?? '',
      ownerName: (map['owner_name'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      website: (map['website'] as String?) ?? '',
      taxId: (map['tax_id'] as String?) ?? '',
      logoPath: map['logo_path'] as String?,
      currencyCode: (map['currency_code'] as String?) ?? 'BDT',
      currencySymbol: (map['currency_symbol'] as String?) ?? '৳',
      currencyDecimals: (map['currency_decimals'] as int?) ?? 2,
      localeCode: (map['locale'] as String?) ?? 'en',
      themeMode: themeModeFromName(map['theme_mode'] as String?),
      invoicePrefix: (map['invoice_prefix'] as String?) ?? 'INV-',
      purchasePrefix: (map['purchase_prefix'] as String?) ?? 'PUR-',
      paymentPrefix: (map['payment_prefix'] as String?) ?? 'PAY-',
      expensePrefix: (map['expense_prefix'] as String?) ?? 'EXP-',
      invoiceFooter: (map['invoice_footer'] as String?) ?? '',
      invoiceTerms: (map['invoice_terms'] as String?) ?? '',
      setupComplete: ((map['setup_complete'] as int?) ?? 0) == 1,
      pinHash: map['pin_hash'] as String?,
      pinSalt: map['pin_salt'] as String?,
      lastBackupAt: map['last_backup_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['last_backup_at'] as int),
    );
  }
}
