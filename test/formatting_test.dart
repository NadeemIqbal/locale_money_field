import 'package:flutter_test/flutter_test.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() {
  MoneyValue v(String s) => MoneyValue.fromDecimalString(s);

  group('formatMoney currency', () {
    test('en-US prefix symbol, comma grouping, dot decimal', () {
      expect(formatMoney(v('1234567.5'), const MoneyConfig(locale: 'en-US', currency: 'USD')),
          r'$1,234,567.50');
    });

    test('de-DE suffix symbol, dot grouping, comma decimal', () {
      expect(formatMoney(v('1234567.5'), const MoneyConfig(locale: 'de-DE', currency: 'EUR')),
          '1.234.567,50 €');
    });

    test('hi-IN Indian grouping (lakh/crore)', () {
      expect(formatMoney(v('1234567.5'), const MoneyConfig(locale: 'hi', currency: 'INR')),
          '₹12,34,567.50');
    });

    test('fr-FR round-trips with comma decimal and trailing symbol', () {
      final out = formatMoney(v('1234567.5'), const MoneyConfig(locale: 'fr-FR', currency: 'EUR'));
      expect(out.endsWith('€'), isTrue);
      expect(out.contains(',50'), isTrue);
      expect(parseMoney(out, const MoneyConfig(locale: 'fr-FR', currency: 'EUR')), v('1234567.50'));
    });

    test('ar-EG uses Arabic-Indic digits and round-trips', () {
      const cfg = MoneyConfig(locale: 'ar-EG', currency: 'EGP');
      final out = formatMoney(v('0'), cfg);
      expect(out.contains('٠'), isTrue, reason: 'expected Arabic-Indic zero');
      expect(out.contains('0'), isFalse, reason: 'no ASCII digits');
      expect(parseMoney(formatMoney(v('1234.5'), cfg), cfg), v('1234.50'));
    });

    test('negative uses locale minus placement', () {
      expect(formatMoney(v('-12.5'), const MoneyConfig(locale: 'en-US', currency: 'USD')),
          r'-$12.50');
    });

    test('rounds half-up to currency fraction digits', () {
      expect(formatMoney(v('1.235'), const MoneyConfig(locale: 'en-US', currency: 'USD')),
          r'$1.24');
      expect(formatMoney(v('1.234'), const MoneyConfig(locale: 'en-US', currency: 'USD')),
          r'$1.23');
    });

    test('JPY has zero fraction digits', () {
      expect(formatMoney(v('1234.6'), const MoneyConfig(locale: 'en-US', currency: 'JPY')),
          '¥1,235');
    });

    test('fractionDigits override wins', () {
      expect(
          formatMoney(v('1.2'),
              const MoneyConfig(locale: 'en-US', currency: 'USD', fractionDigits: 4)),
          r'$1.2000');
    });

    test('grouping can be disabled', () {
      expect(
          formatMoney(v('1234567'),
              const MoneyConfig(locale: 'en-US', currency: 'USD', groupingEnabled: false)),
          r'$1234567.00');
    });

    test('keeps precision for very large amounts', () {
      expect(
          formatMoney(v('12345678901234567.89'),
              const MoneyConfig(locale: 'en-US', currency: 'USD')),
          r'$12,345,678,901,234,567.89');
    });
  });

  group('formatMoney number-only', () {
    test('en-US grouping, trailing digits preserved', () {
      expect(formatMoney(v('1234567.5'), const MoneyConfig(locale: 'en-US')), '1,234,567.5');
    });

    test('hi Indian grouping', () {
      expect(formatMoney(v('1234567'), const MoneyConfig(locale: 'hi')), '12,34,567');
    });

    test('de-DE comma decimal', () {
      expect(formatMoney(v('1234.5'), const MoneyConfig(locale: 'de-DE')), '1.234,5');
    });

    test('null formats to empty string', () {
      expect(formatMoney(null, const MoneyConfig(locale: 'en-US')), '');
    });
  });
}
