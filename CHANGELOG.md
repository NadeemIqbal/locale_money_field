## 0.1.0

Initial release.

- `MoneyValue`: exact, precision-safe value model backed by `BigInt` minor units
  and a scale.
- `MoneyConfig`: immutable locale and behaviour configuration (locale, currency,
  fraction digits, sign, bounds, symbol position, grouping, symbol override).
- `formatMoney` / `parseMoney` / `applyMoneyEdit` / `isMoneySignificant`: pure
  engine functions backed by CLDR data from `package:intl`.
- `MoneyInputFormatter`: locale-aware `TextInputFormatter` with a
  significant-character caret and separator-aware backspace.
- `MoneyEditingController`: a `TextEditingController` exposing the parsed
  `moneyValue` and live reformatting on config change.
- `MoneyField`: batteries-included, locale-aware money / number text field.
- Pluggable `MoneyFormatter` strategy with a default `IntlMoneyFormatter`.
