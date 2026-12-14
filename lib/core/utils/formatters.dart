/// Date, number and percentage formatting helpers.
///
/// `intl` is deliberately not used: the app formats dates itself so that the
/// Bangla month names come from the bundled translation table and the project
/// keeps a minimal, version-stable dependency set.
library;

class DateFormats {
  static String two(int value) => value.toString().padLeft(2, '0');

  /// 05 Mar 2026
  static String date(DateTime value, {List<String>? months}) {
    final String month = months != null && months.length >= 12
        ? months[value.month - 1]
        : _englishMonths[value.month - 1];
    return '${two(value.day)} $month ${value.year}';
  }

  /// 05/03/2026
  static String numeric(DateTime value) =>
      '${two(value.day)}/${two(value.month)}/${value.year}';

  /// 2026-03-05 (used in CSV/backup file names and headers)
  static String iso(DateTime value) =>
      '${value.year}-${two(value.month)}-${two(value.day)}';

  /// 05 Mar 2026, 14:05
  static String dateTime(DateTime value, {List<String>? months}) =>
      '${date(value, months: months)} ${two(value.hour)}:${two(value.minute)}';

  /// Mar 2026
  static String monthYear(DateTime value, {List<String>? months}) {
    final String month = months != null && months.length >= 12
        ? months[value.month - 1]
        : _englishMonths[value.month - 1];
    return '$month ${value.year}';
  }

  /// Timestamp for file names: 20260305-1405
  static String stamp(DateTime value) =>
      '${value.year}${two(value.month)}${two(value.day)}-'
      '${two(value.hour)}${two(value.minute)}';

  static DateTime startOfDay(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime endOfDay(DateTime value) =>
      DateTime(value.year, value.month, value.day, 23, 59, 59, 999);

  static DateTime startOfMonth(DateTime value) =>
      DateTime(value.year, value.month);

  static DateTime endOfMonth(DateTime value) =>
      DateTime(value.year, value.month + 1, 0, 23, 59, 59, 999);

  static DateTime startOfYear(DateTime value) => DateTime(value.year);

  static DateTime endOfYear(DateTime value) =>
      DateTime(value.year, 12, 31, 23, 59, 59, 999);

  static const List<String> _englishMonths = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Friendly relative label used by the dashboard.
  static String relative(DateTime value, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final int days = startOfDay(reference).difference(startOfDay(value)).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    return date(value);
  }
}

abstract final class PercentFormats {
  /// 12.345 -> "12.3%"
  static String oneDecimal(double value) => '${value.toStringAsFixed(1)}%';

  /// 0.0525 -> "5.25%"
  static String fromBps(int bps) {
    final double percent = bps / 100;
    final String text = percent.toStringAsFixed(percent % 1 == 0 ? 0 : 2);
    return '$text%';
  }
}

/// Small helpers for safely reading SQLite result maps.
extension SqlMapX on Map<String, Object?> {
  int intOf(String key, {int fallback = 0}) {
    final Object? value = this[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  int? intOrNull(String key) {
    final Object? value = this[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  double doubleOf(String key, {double fallback = 0}) {
    final Object? value = this[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  String stringOf(String key, {String fallback = ''}) {
    final Object? value = this[key];
    if (value == null) return fallback;
    return value.toString();
  }

  String? stringOrNull(String key) {
    final Object? value = this[key];
    if (value == null) return null;
    final String text = value.toString();
    return text.isEmpty ? null : text;
  }

  bool boolOf(String key) => intOf(key) == 1;

  DateTime dateOf(String key) =>
      DateTime.fromMillisecondsSinceEpoch(intOf(key));
}
