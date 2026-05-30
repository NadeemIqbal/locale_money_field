import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() {
  const usd = MoneyConfig(locale: 'en-US', currency: 'USD');

  Future<void> pumpField(
    WidgetTester tester, {
    MoneyConfig config = usd,
    MoneyEditingController? controller,
    MoneyValue? initialValue,
    ValueChanged<MoneyValue?>? onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MoneyField(
            config: config,
            controller: controller,
            initialValue: initialValue,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }

  group('MoneyField widget', () {
    testWidgets('formats typed digits and reports the parsed value',
        (tester) async {
      MoneyValue? last;
      await pumpField(tester, onChanged: (v) => last = v);

      await tester.enterText(find.byType(TextField), '1234');
      await tester.pump();

      expect(find.text(r'$1,234'), findsOneWidget);
      expect(last, MoneyValue.fromDecimalString('1234'));
    });

    testWidgets('renders the initial value formatted', (tester) async {
      await pumpField(
        tester,
        initialValue: MoneyValue.fromDecimalString('9.5'),
      );
      expect(find.text(r'$9.50'), findsOneWidget);
    });

    testWidgets('reports null when cleared', (tester) async {
      MoneyValue? last = MoneyValue.fromDecimalString('1');
      var fired = false;
      await pumpField(tester, onChanged: (v) {
        last = v;
        fired = true;
      });

      await tester.enterText(find.byType(TextField), '12');
      await tester.pump();
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();

      expect(fired, isTrue);
      expect(last, isNull);
    });

    testWidgets('uses an externally supplied controller', (tester) async {
      const deEur = MoneyConfig(locale: 'de-DE', currency: 'EUR');
      final amount = MoneyValue.fromDecimalString('1234.5');
      final controller = MoneyEditingController(config: deEur, value: amount);
      addTearDown(controller.dispose);

      await pumpField(tester, controller: controller);

      // Derive the expected string so the (narrow no-break) space intl puts
      // before the symbol matches exactly; spacing is asserted in the
      // formatting tests.
      expect(find.text(formatMoney(amount, deEur)), findsOneWidget);
      expect(controller.moneyValue, amount);
    });
  });

  group('MoneyEditingController', () {
    test('exposes and reformats the parsed value', () {
      final controller = MoneyEditingController(config: usd);
      addTearDown(controller.dispose);

      controller.moneyValue = MoneyValue.fromDecimalString('1234.5');
      expect(controller.text, r'$1,234.50');
      expect(controller.moneyValue, MoneyValue.fromDecimalString('1234.50'));

      controller.moneyValue = null;
      expect(controller.text, '');
      expect(controller.moneyValue, isNull);
    });

    test('changing config reformats the current contents', () {
      final controller = MoneyEditingController(
        config: usd,
        value: MoneyValue.fromDecimalString('1234.5'),
      );
      addTearDown(controller.dispose);
      expect(controller.text, r'$1,234.50');

      const deEur = MoneyConfig(locale: 'de-DE', currency: 'EUR');
      controller.config = deEur;
      expect(controller.text, formatMoney(MoneyValue.fromDecimalString('1234.5'), deEur));
    });
  });

  group('MoneyInputFormatter.formatEditUpdate', () {
    const formatter = MoneyInputFormatter(config: usd);

    TextEditingValue edit(String oldText, String newText, int caret) {
      return formatter.formatEditUpdate(
        TextEditingValue(
          text: oldText,
          selection: TextSelection.collapsed(offset: oldText.length),
        ),
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: caret),
        ),
      );
    }

    test('groups while typing and keeps caret at the end', () {
      final r = edit('', '1234', 4);
      expect(r.text, r'$1,234');
      expect(r.selection.baseOffset, 6);
    });

    test('backspacing a grouping separator removes the digit before it', () {
      // "$12,|345" backspacing the comma deletes the "2", not just the comma,
      // and leaves the caret right after the surviving "1".
      final r = edit(r'$12,345', r'$12345', 3);
      expect(r.text, r'$1,345');
      expect(r.selection.baseOffset, 2);
    });

    test('rejects an edit that exceeds the max bound', () {
      final bounded = MoneyInputFormatter(
        config: MoneyConfig(
          locale: 'en-US',
          currency: 'USD',
          max: MoneyValue.fromDecimalString('100'),
        ),
      );
      const old = TextEditingValue(
        text: r'$99',
        selection: TextSelection.collapsed(offset: 3),
      );
      // Typing a third digit would make $991 > $100, so the edit is rejected
      // and the previous content is preserved unchanged.
      final r = bounded.formatEditUpdate(
        old,
        const TextEditingValue(
          text: r'$991',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      expect(r, old);
    });
  });
}
