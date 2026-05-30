import 'package:flutter/widgets.dart';

import 'engine.dart';
import 'formatter.dart';
import 'money_value.dart';

/// A [TextEditingController] that understands money.
///
/// It keeps the displayed text formatted for [config] and exposes the parsed
/// amount as [moneyValue]. (The name is `moneyValue` rather than `value`
/// because [TextEditingController.value] already holds the [TextEditingValue].)
///
/// Pair it with [inputFormatter] on any `TextField`, or let [MoneyField] wire
/// everything for you.
class MoneyEditingController extends TextEditingController {
  MoneyEditingController({
    required MoneyConfig config,
    MoneyValue? value,
    this.formatter = const IntlMoneyFormatter(),
  })  : _config = config,
        super(text: value == null ? '' : formatter.format(value, config));

  MoneyConfig _config;
  final MoneyFormatter formatter;

  /// The active configuration. Updating it reformats the current contents.
  MoneyConfig get config => _config;
  set config(MoneyConfig next) {
    if (next == _config) return;
    final current = moneyValue;
    _config = next;
    text = current == null ? '' : formatter.format(current, next);
  }

  /// A formatter bound to this controller's [config], ready to drop into a
  /// `TextField`'s `inputFormatters`.
  MoneyInputFormatter get inputFormatter =>
      MoneyInputFormatter(config: _config, formatter: formatter);

  /// The parsed amount, or null when the field is empty.
  MoneyValue? get moneyValue => formatter.parse(text, _config);

  /// Sets the field to the canonical formatting of [next].
  set moneyValue(MoneyValue? next) {
    final formatted = next == null ? '' : formatter.format(next, _config);
    value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
