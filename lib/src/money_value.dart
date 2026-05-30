/// An exact, precision-safe monetary or numeric value.
///
/// The amount is stored as a signed [BigInt] count of [minorUnits] together
/// with a [scale] (the number of fraction digits). For example `1234.56` is
/// `minorUnits = 123456`, `scale = 2`.
///
/// Using [BigInt] keeps the value exact on every target, including the web
/// where `int` is an IEEE-754 double, so amounts with 16 or more digits never
/// drift. Never round-trip a money value through `double`.
class MoneyValue implements Comparable<MoneyValue> {
  MoneyValue(this.minorUnits, this.scale)
      : assert(scale >= 0, 'scale must be >= 0');

  /// Signed count of the smallest representable unit at this [scale].
  final BigInt minorUnits;

  /// Number of fraction digits encoded in [minorUnits].
  final int scale;

  /// The value `0` with no fraction digits.
  static final MoneyValue zero = MoneyValue(BigInt.zero, 0);

  /// Builds a value from a raw minor-unit count (e.g. cents) and a [scale].
  factory MoneyValue.fromMinorUnits(BigInt minorUnits, {int scale = 2}) =>
      MoneyValue(minorUnits, scale);

  /// Parses a canonical decimal string such as `"1234.56"`, `"-7"`, or `".5"`.
  ///
  /// Accepts an optional leading sign and a single `.` decimal point. Throws a
  /// [FormatException] for anything else; use the locale-aware `parseMoney`
  /// for user input.
  factory MoneyValue.fromDecimalString(String source) {
    var str = source.trim();
    if (str.isEmpty) {
      throw const FormatException('Empty money string');
    }
    var negative = false;
    if (str.startsWith('-')) {
      negative = true;
      str = str.substring(1);
    } else if (str.startsWith('+')) {
      str = str.substring(1);
    }
    final dot = str.indexOf('.');
    var intPart = dot < 0 ? str : str.substring(0, dot);
    final fracPart = dot < 0 ? '' : str.substring(dot + 1);
    if (intPart.isEmpty) intPart = '0';
    final digits = '$intPart$fracPart';
    if (digits.isEmpty || !_digitsOnly.hasMatch(digits)) {
      throw FormatException('Invalid money string', source);
    }
    var minor = BigInt.parse(digits);
    if (negative) minor = -minor;
    return MoneyValue(minor, fracPart.length);
  }

  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  /// Whether the value is strictly less than zero.
  bool get isNegative => minorUnits.isNegative;

  /// The canonical, locale-independent decimal string (`.` decimal mark, no
  /// grouping), e.g. `"1234.56"` or `"-0.05"`.
  String get decimalString {
    final negative = minorUnits.isNegative;
    var digits = minorUnits.abs().toString();
    if (scale == 0) return negative ? '-$digits' : digits;
    if (digits.length <= scale) {
      digits = digits.padLeft(scale + 1, '0');
    }
    final cut = digits.length - scale;
    final body = '${digits.substring(0, cut)}.${digits.substring(cut)}';
    return negative ? '-$body' : body;
  }

  /// Returns this value re-expressed at [newScale], padding with zeros or
  /// rounding half-up when shrinking the scale.
  MoneyValue rescale(int newScale) {
    assert(newScale >= 0);
    if (newScale == scale) return this;
    if (newScale > scale) {
      final factor = _pow10(newScale - scale);
      return MoneyValue(minorUnits * factor, newScale);
    }
    final factor = _pow10(scale - newScale);
    final negative = minorUnits.isNegative;
    final abs = minorUnits.abs();
    final quotient = abs ~/ factor;
    final remainder = abs % factor;
    final rounded =
        remainder * BigInt.two >= factor ? quotient + BigInt.one : quotient;
    return MoneyValue(negative ? -rounded : rounded, newScale);
  }

  /// A lossy `double` view, provided only for interop. Do not use it for
  /// arithmetic that must stay exact.
  double toDouble() => double.parse(decimalString);

  @override
  int compareTo(MoneyValue other) {
    if (scale == other.scale) return minorUnits.compareTo(other.minorUnits);
    final common = scale > other.scale ? scale : other.scale;
    final a = minorUnits * _pow10(common - scale);
    final b = other.minorUnits * _pow10(common - other.scale);
    return a.compareTo(b);
  }

  bool operator <(MoneyValue other) => compareTo(other) < 0;
  bool operator <=(MoneyValue other) => compareTo(other) <= 0;
  bool operator >(MoneyValue other) => compareTo(other) > 0;
  bool operator >=(MoneyValue other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is MoneyValue && compareTo(other) == 0;

  @override
  int get hashCode {
    // Normalize trailing zeros so 1.5 and 1.50 hash equally.
    var minor = minorUnits;
    var sc = scale;
    final ten = BigInt.from(10);
    while (sc > 0 && minor != BigInt.zero && minor % ten == BigInt.zero) {
      minor = minor ~/ ten;
      sc--;
    }
    if (minor == BigInt.zero) sc = 0;
    return Object.hash(minor, sc);
  }

  @override
  String toString() => decimalString;

  static BigInt _pow10(int exponent) => BigInt.from(10).pow(exponent);
}
