/// Locale-aware money and number input for Flutter.
///
/// The package is layered so you can adopt as much or as little as you need:
///
///  * [formatMoney] / [parseMoney] - pure functions over [MoneyValue].
///  * [MoneyInputFormatter] - a [TextInputFormatter] for any `TextField`.
///  * [MoneyEditingController] - a controller exposing the parsed [MoneyValue].
///  * [MoneyField] - a batteries-included widget.
library;

export 'src/money_value.dart';
export 'src/engine.dart'
    show
        MoneyConfig,
        SymbolPosition,
        MoneyFormatter,
        IntlMoneyFormatter,
        MoneyEditResult,
        formatMoney,
        parseMoney,
        applyMoneyEdit,
        isMoneySignificant;
export 'src/formatter.dart';
export 'src/controller.dart';
export 'src/money_field.dart';
