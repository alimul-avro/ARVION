import 'package:arvion/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyFormat.parse', () {
    test('parses plain decimal amounts into minor units', () {
      expect(MoneyFormat.parse('1234.56'), 123456);
      expect(MoneyFormat.parse('0.05'), 5);
      expect(MoneyFormat.parse('10'), 1000);
      expect(MoneyFormat.parse('0'), 0);
    });

    test('ignores grouping separators and surrounding spaces', () {
      expect(MoneyFormat.parse(' 1,234.50 '), 123450);
      expect(MoneyFormat.parse('12,000'), 1200000);
    });

    test('rounds half away from zero instead of using binary floats', () {
      expect(MoneyFormat.parse('0.005'), 1);
      expect(MoneyFormat.parse('0.004'), 0);
      expect(MoneyFormat.parse('19.999'), 2000);
    });

    test('returns null for text that is not a number', () {
      expect(MoneyFormat.parse('abc'), isNull);
      expect(MoneyFormat.parse(''), isNull);
    });

    test('keeps large amounts exact', () {
      expect(MoneyFormat.parse('99999999.99'), 9999999999);
    });
  });

  group('MoneyFormat.format', () {
    test('formats with symbol and grouping', () {
      expect(
        MoneyFormat.format(123456, symbol: '৳', decimals: 2),
        '৳ 1,234.56',
      );
    });

    test('supports currencies without decimals', () {
      expect(MoneyFormat.format(123456, symbol: '¥', decimals: 0), '¥ 123,456');
    });

    test('formats negatives', () {
      expect(MoneyFormat.format(-5000, decimals: 2, withSymbol: false), '-50.00');
    });

    test('plain output can be parsed back to the same value', () {
      for (final int value in <int>[0, 1, 99, 100, 123456, 9999999999]) {
        final String text = MoneyFormat.plain(value, grouping: false);
        expect(MoneyFormat.parse(text), value, reason: 'round trip for $value');
      }
    });
  });
}
