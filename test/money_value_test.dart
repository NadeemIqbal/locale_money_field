import 'package:flutter_test/flutter_test.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() {
  group('MoneyValue', () {
    test('fromDecimalString parses sign, integer and fraction', () {
      expect(MoneyValue.fromDecimalString('1234.56').minorUnits, BigInt.from(123456));
      expect(MoneyValue.fromDecimalString('1234.56').scale, 2);
      expect(MoneyValue.fromDecimalString('-7').minorUnits, BigInt.from(-7));
      expect(MoneyValue.fromDecimalString('-7').scale, 0);
      expect(MoneyValue.fromDecimalString('.5').decimalString, '0.5');
      expect(MoneyValue.fromDecimalString('+3.0').decimalString, '3.0');
    });

    test('fromDecimalString rejects junk', () {
      expect(() => MoneyValue.fromDecimalString('1.2.3'), throwsFormatException);
      expect(() => MoneyValue.fromDecimalString('abc'), throwsFormatException);
      expect(() => MoneyValue.fromDecimalString(''), throwsFormatException);
    });

    test('decimalString round-trips', () {
      for (final s in ['0', '0.00', '-0.05', '1000000', '12345678901234567.89']) {
        expect(MoneyValue.fromDecimalString(s).decimalString, s);
      }
    });

    test('keeps 17+ digit precision (no float drift)', () {
      final v = MoneyValue.fromDecimalString('12345678901234567.89');
      expect(v.minorUnits, BigInt.parse('1234567890123456789'));
      expect(v.decimalString, '12345678901234567.89');
    });

    test('equality is numeric across scales', () {
      expect(MoneyValue.fromDecimalString('1.5'),
          MoneyValue.fromDecimalString('1.50'));
      expect(MoneyValue.fromDecimalString('1.5').hashCode,
          MoneyValue.fromDecimalString('1.500').hashCode);
      expect(MoneyValue.fromDecimalString('1.5'),
          isNot(MoneyValue.fromDecimalString('1.51')));
    });

    test('compareTo aligns scales', () {
      expect(MoneyValue.fromDecimalString('1.5')
          .compareTo(MoneyValue.fromDecimalString('1.50')), 0);
      expect(MoneyValue.fromDecimalString('2').compareTo(MoneyValue.fromDecimalString('1.99')), greaterThan(0));
      expect(MoneyValue.fromDecimalString('-5') < MoneyValue.fromDecimalString('0'), isTrue);
    });

    test('rescale rounds half-up when shrinking', () {
      expect(MoneyValue.fromDecimalString('1.235').rescale(2).decimalString, '1.24');
      expect(MoneyValue.fromDecimalString('1.234').rescale(2).decimalString, '1.23');
      expect(MoneyValue.fromDecimalString('-1.235').rescale(2).decimalString, '-1.24');
      expect(MoneyValue.fromDecimalString('1.2').rescale(4).decimalString, '1.2000');
    });
  });
}
