import 'package:flutter_test/flutter_test.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() {
  const usd = MoneyConfig(locale: 'en-US', currency: 'USD');
  const deNum = MoneyConfig(locale: 'de-DE');
  const enNum = MoneyConfig(locale: 'en-US');

  void expectEdit(
    String raw,
    int caret,
    MoneyConfig cfg, {
    String? text,
    int? sel,
    String? value,
    bool valueIsNull = false,
    bool rejected = false,
  }) {
    final r = applyMoneyEdit(raw, caret, cfg);
    if (rejected) {
      expect(r.rejected, isTrue, reason: 'expected edit "$raw"@$caret rejected');
      return;
    }
    expect(r.rejected, isFalse);
    if (text != null) expect(r.text, text, reason: 'text for "$raw"@$caret');
    if (sel != null) expect(r.selection, sel, reason: 'caret for "$raw"@$caret');
    if (valueIsNull) {
      expect(r.value, isNull, reason: 'value for "$raw"@$caret');
    } else if (value != null) {
      expect(r.value, MoneyValue.fromDecimalString(value),
          reason: 'value for "$raw"@$caret');
    }
  }

  group('caret algorithm (currency)', () {
    test('typing at the end groups and keeps caret at end', () {
      expectEdit('1234', 4, usd, text: r'$1,234', sel: 6, value: '1234');
    });

    test('mid-string insert keeps caret right after the typed digit', () {
      // "$1,2|34" + "5" => raw "$1,2534"@5
      expectEdit('\$1,2534', 5, usd, text: r'$12,534', sel: 5, value: '12534');
    });

    test('backspace on a grouping separator is a no-op for the value', () {
      // "$1,|234" backspace the comma => raw "$1234"@2
      expectEdit('\$1234', 2, usd, text: r'$1,234', sel: 2, value: '1234');
    });

    test('trailing decimal separator is preserved while typing', () {
      expectEdit('12.', 3, usd, text: r'$12.', sel: 4, value: '12');
    });

    test('leading zeros collapse', () {
      expectEdit('0012', 4, usd, text: r'$12', sel: 3, value: '12');
    });

    test('empty stays empty', () {
      expectEdit('', 0, usd, text: '', sel: 0, valueIsNull: true);
    });

    test('sign only shows just the minus', () {
      expectEdit('-', 1, usd, text: '-', sel: 1, valueIsNull: true);
    });

    test('select-all then type replaces', () {
      expectEdit('9', 1, usd, text: r'$9', sel: 2, value: '9');
    });

    test('pasting an already-formatted amount is stable', () {
      expectEdit('\$1,234.56', 9, usd, text: r'$1,234.56', sel: 9, value: '1234.56');
    });

    test('pasting junk is sanitized to the significant characters', () {
      expectEdit('abc1.2', 6, usd, text: r'$1.2', sel: 4, value: '1.2');
    });

    test('extra fraction digits beyond the currency max are dropped', () {
      expectEdit('1.234', 5, usd, text: r'$1.23', sel: 5, value: '1.23');
    });
  });

  group('caret algorithm (bounds)', () {
    test('rejects values above max', () {
      final cfg = MoneyConfig(
          locale: 'en-US', currency: 'USD', max: MoneyValue.fromDecimalString('100'));
      expectEdit('150', 3, cfg, rejected: true);
      expectEdit('99', 2, cfg, text: r'$99', value: '99');
    });

    test('rejects values below min', () {
      final cfg = MoneyConfig(locale: 'en-US', currency: 'USD', min: MoneyValue.zero);
      expectEdit('-5', 2, cfg, rejected: true);
      expectEdit('5', 1, cfg, text: r'$5', value: '5');
    });
  });

  group('caret algorithm (other locales / number mode)', () {
    test('de-DE number grouping uses dot', () {
      expectEdit('1234', 4, deNum, text: '1.234', sel: 5, value: '1234');
    });

    test('de-DE comma decimal while typing', () {
      expectEdit('1234,5', 6, deNum, text: '1.234,5', sel: 7, value: '1234.5');
    });

    test('number mode allows more fraction digits than currency', () {
      expectEdit('1.234', 5, enNum, text: '1.234', sel: 5, value: '1.234');
    });
  });
}
