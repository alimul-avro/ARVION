/// Exact money arithmetic.
///
/// Every monetary amount in ARVION is stored and computed as an integer number
/// of *minor units* (paisa, cents, fils ...). Binary floating point is never the
/// authoritative representation of money - it only ever appears as an
/// intermediate that is immediately rounded back to an integer here.
library;

import 'dart:math' as math;

class Money {
  const Money(this.minorUnits);

  /// Amount in minor units. Never a percentage or a float.
  final int minorUnits;

  static const Money zero = Money(0);

  Money operator +(Money other) => Money(minorUnits + other.minorUnits);
  Money operator -(Money other) => Money(minorUnits - other.minorUnits);
  Money operator *(int factor) => Money(minorUnits * factor);

  bool get isZero => minorUnits == 0;
  bool get isNegative => minorUnits < 0;
  bool get isPositive => minorUnits > 0;

  int compareTo(Money other) => minorUnits.compareTo(other.minorUnits);

  @override
  bool operator ==(Object other) => other is Money && other.minorUnits == minorUnits;

  @override
  int get hashCode => minorUnits.hashCode;

  @override
  String toString() => 'Money($minorUnits)';

  /// Rounds a major-unit value (e.g. 12.5 => 1250 with 2 decimals) half-up.
  static int fromMajor(num value, {int decimals = 2}) {
    final int scale = _scale(decimals);
    final num scaled = value * scale;
    if (scaled < 0) return -((-scaled).round());
    return scaled.round();
  }

  static double toMajor(int minorUnits, {int decimals = 2}) =>
      minorUnits / _scale(decimals);

  static int _scale(int decimals) => math.pow(10, decimals).toInt();
}

/// Formatting/parsing for amounts in the user's configured currency.
abstract final class MoneyFormat {
  /// Groups the integer part with thousands separators, e.g. 123456 (2 dp)
  /// => "1,234.56". Negative amounts render as "-1,234.56".
  static String plain(int minorUnits, {int decimals = 2, bool grouping = true}) {
    final bool negative = minorUnits < 0;
    final int abs = minorUnits.abs();
    final int scale = math.pow(10, decimals).toInt();
    final int whole = decimals == 0 ? abs : abs ~/ scale;
    final String fraction = decimals == 0
        ? ''
        : '.${(abs % scale).toString().padLeft(decimals, '0')}';
    final String body = grouping ? group(whole) : whole.toString();
    return '${negative ? '-' : ''}$body$fraction';
  }

  static String group(int value) {
    final String digits = value.toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final int fromEnd = digits.length - i;
      buffer.write(digits[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buffer.write(',');
    }
    return buffer.toString();
  }

  /// Currency string with symbol, e.g. "৳ 1,234.56".
  static String format(
    int minorUnits, {
    String symbol = '৳',
    int decimals = 2,
    bool withSymbol = true,
  }) {
    final String body = plain(minorUnits, decimals: decimals);
    if (!withSymbol || symbol.isEmpty) return body;
    return '$symbol $body';
  }

  /// Compact form for dashboard tiles: 1.2K, 3.4L (lakh) is intentionally not
  /// used so numbers stay unambiguous across locales.
  static String compact(int minorUnits, {String symbol = '', int decimals = 2}) {
    final double major = Money.toMajor(minorUnits, decimals: decimals);
    final double abs = major.abs();
    final String sign = major < 0 ? '-' : '';
    String body;
    if (abs >= 1000000) {
      body = '${(abs / 1000000).toStringAsFixed(2)}M';
    } else if (abs >= 10000) {
      body = '${(abs / 1000).toStringAsFixed(1)}K';
    } else {
      body = abs.toStringAsFixed(abs % 1 == 0 ? 0 : 2);
    }
    return '$sign${symbol.isEmpty ? '' : '$symbol '}$body';
  }

  /// Parses user input such as "1,250.50" or "1250" into minor units.
  /// Returns null when the text is not a valid amount.
  static int? parse(String input, {int decimals = 2}) {
    final String cleaned = input
        .replaceAll(',', '')
        .replaceAll('\u00A0', '')
        .replaceAll(' ', '')
        .replaceAll('_', '')
        .trim();
    if (cleaned.isEmpty) return null;
    final double? value = double.tryParse(cleaned);
    if (value == null || value.isNaN || value.isInfinite) return null;
    return Money.fromMajor(value, decimals: decimals);
  }
}
