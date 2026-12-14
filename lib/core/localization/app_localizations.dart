import 'package:flutter/material.dart';

import 'translations_bn.dart';
import 'translations_en.dart';

/// Application strings. English and Bangla are bundled; the selected language
/// is persisted with the business profile and applied at runtime.
///
/// A hand-written delegate is used instead of generated ARB files so that the
/// project stays buildable with the plain Flutter SDK (no code-generation step
/// before `flutter run`). Keys live in `translations_en.dart` /
/// `translations_bn.dart`; see docs/LOCALIZATION.md.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('bn'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? instance =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(instance != null, 'AppLocalizations not found in the widget tree');
    return instance ?? AppLocalizations(const Locale('en'));
  }

  bool get isBangla => locale.languageCode == 'bn';

  /// True when the resolved text direction is right-to-left (not used by
  /// English/Bangla, kept for future locales).
  TextDirection get textDirection =>
      isBangla ? TextDirection.ltr : TextDirection.ltr;

  Map<String, String> get _table => isBangla ? kBangla : kEnglish;

  /// Translate [key]. Falls back to English, then to the key itself so that a
  /// missing translation is visible instead of crashing.
  String t(String key, {Map<String, String>? args}) {
    String value = _table[key] ?? kEnglish[key] ?? key;
    if (args != null) {
      for (final MapEntry<String, String> entry in args.entries) {
        value = value.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return value;
  }

  /// Month name for the active language.
  String month(int month) {
    const List<String> en = <String>[
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    const List<String> bn = <String>[
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
      'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
    ];
    final int index = (month - 1).clamp(0, 11);
    return isBangla ? bn[index] : en[index];
  }

  /// Short weekday label (1 = Monday).
  String weekday(int weekday) {
    const List<String> en = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const List<String> bn = <String>['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'];
    final int index = (weekday - 1).clamp(0, 6);
    return isBangla ? bn[index] : en[index];
  }

  /// Convenient list of translated month short names, used by charts.
  List<String> get shortMonths {
    const List<String> en = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const List<String> bn = <String>[
      'জানু', 'ফেব', 'মার্চ', 'এপ্রি', 'মে', 'জুন',
      'জুলা', 'আগ', 'সেপ্ট', 'অক্টো', 'নভে', 'ডিসে',
    ];
    return isBangla ? bn : en;
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales
          .any((Locale l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

/// Shorthand: `context.tr('customers.title')`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  String tr(String key, {Map<String, String>? args}) =>
      AppLocalizations.of(this).t(key, args: args);
}
