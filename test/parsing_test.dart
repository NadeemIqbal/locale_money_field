import 'package:flutter_test/flutter_test.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() {
  MoneyValue v(String s) => MoneyValue.fromDecimalString(s);

  group('parseMoney', () {
    test('en-US strips grouping and currency symbol', () {
      expect(parseMoney(r'$1,234.56', const MoneyConfig(locale: 'en-US', currency: 'USD')),
          v('1234.56'));
      expect(parseMoney('1,234.56', const MoneyConfig(locale: 'en-US')), v('1234.56'));
    });

    test('de-DE interprets dot as grouping and comma as decimal', () {
      expect(parseMoney('1.234,56', const MoneyConfig(locale: 'de-DE')), v('1234.56'));
      expect(parseMoney('1234,5', const MoneyConfig(locale: 'de-DE')), v('1234.5'));
    });

    test('accepts a typed ASCII dot in comma-decimal locales as decimal', () {
      // de groups on '.', so a typed '.' is treated as grouping (ignored),
      // while ',' is the decimal mark.
      expect(parseMoney('1.5', const MoneyConfig(locale: 'de-DE')), v('15'));
      expect(parseMoney('1,5', const MoneyConfig(locale: 'de-DE')), v('1.5'));
    });

    test('empty and sign-only parse to null', () {
      expect(parseMoney('', const MoneyConfig(locale: 'en-US')), isNull);
      expect(parseMoney('-', const MoneyConfig(locale: 'en-US')), isNull);
      expect(parseMoney('   ', const MoneyConfig(locale: 'en-US')), isNull);
      expect(parseMoney('abc', const MoneyConfig(locale: 'en-US')), isNull);
    });

    test('negative respected only when allowed', () {
      expect(parseMoney('-12.5', const MoneyConfig(locale: 'en-US')), v('-12.5'));
      expect(
          parseMoney('-12.5', const MoneyConfig(locale: 'en-US', allowNegative: false)),
          v('12.5'));
    });

    test('clamps fraction digits to the currency maximum', () {
      expect(parseMoney('1.239', const MoneyConfig(locale: 'en-US', currency: 'USD')),
          v('1.23'));
    });

    test('round-trips localized (Persian) digits', () {
      const cfg = MoneyConfig(locale: 'fa', currency: 'USD');
      final formatted = formatMoney(v('1234.5'), cfg);
      expect(parseMoney(formatted, cfg), v('1234.50'));
    });

    test('leading zeros normalize through the value', () {
      expect(parseMoney('0012', const MoneyConfig(locale: 'en-US')), v('12'));
      expect(parseMoney('000', const MoneyConfig(locale: 'en-US')), v('0'));
    });
  });
}
