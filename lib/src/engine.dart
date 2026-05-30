import 'package:intl/intl.dart';
import 'package:intl/number_symbols.dart';
import 'package:intl/number_symbols_data.dart';

import 'money_value.dart';

/// Where the currency symbol sits relative to the number.
enum SymbolPosition { prefix, suffix }

/// Locale and behaviour configuration for formatting and parsing.
///
/// Every field is optional and the object is immutable, so new capabilities can
/// be added later without breaking callers. Pass [currency] for currency mode;
/// leave it null for plain number mode.
class MoneyConfig {
  const MoneyConfig({
    this.locale,
    this.currency,
    this.fractionDigits,
    this.allowNegative = true,
    this.min,
    this.max,
    this.symbolPosition,
    this.groupingEnabled = true,
    this.currencySymbol,
  });

  /// BCP-47 / ICU locale id (e.g. `en-US`, `de-DE`, `ar`). Falls back to the
  /// ambient [Intl.getCurrentLocale] when null.
  final String? locale;

  /// ISO 4217 code (e.g. `USD`). When null the field is a plain number input.
  final String? currency;

  /// Forces a fixed number of fraction digits, overriding the currency default.
  final int? fractionDigits;

  /// Whether a leading sign / negative values are accepted.
  final bool allowNegative;

  /// Inclusive lower bound. Edits that would go below it are rejected.
  final MoneyValue? min;

  /// Inclusive upper bound. Edits that would exceed it are rejected.
  final MoneyValue? max;

  /// Overrides the locale's symbol placement.
  final SymbolPosition? symbolPosition;

  /// Whether grouping separators are inserted.
  final bool groupingEnabled;

  /// Overrides the glyph used for the currency symbol.
  final String? currencySymbol;

  String get _cacheKey => [
        locale ?? Intl.getCurrentLocale(),
        currency ?? '',
        fractionDigits?.toString() ?? '',
        symbolPosition?.name ?? '',
        groupingEnabled ? '1' : '0',
        currencySymbol ?? '',
      ].join('|');
}

/// The outcome of applying a single user edit: the reformatted [text], the new
/// caret offset [selection], and the parsed [value]. When [rejected] is true
/// the edit violates a bound and the caller should keep the previous content.
class MoneyEditResult {
  const MoneyEditResult({
    required this.text,
    required this.selection,
    required this.value,
    this.rejected = false,
  });

  const MoneyEditResult.rejected()
      : text = '',
        selection = 0,
        value = null,
        rejected = true;

  final String text;
  final int selection;
  final MoneyValue? value;
  final bool rejected;
}

/// Pluggable formatting/parsing strategy. Swap in a custom implementation to
/// change behaviour without forking the field.
abstract class MoneyFormatter {
  String format(MoneyValue? value, MoneyConfig config);
  MoneyValue? parse(String text, MoneyConfig config);
  MoneyEditResult applyEdit(String text, int caret, MoneyConfig config);
}

/// Default [MoneyFormatter] backed by CLDR data from `package:intl`.
class IntlMoneyFormatter implements MoneyFormatter {
  const IntlMoneyFormatter();

  @override
  String format(MoneyValue? value, MoneyConfig config) =>
      formatMoney(value, config);

  @override
  MoneyValue? parse(String text, MoneyConfig config) =>
      parseMoney(text, config);

  @override
  MoneyEditResult applyEdit(String text, int caret, MoneyConfig config) =>
      applyMoneyEdit(text, caret, config);
}

/// Formats [value] into canonical, fully padded locale text. Returns the empty
/// string for a null value.
String formatMoney(MoneyValue? value, MoneyConfig config) {
  if (value == null) return '';
  final r = _resolve(config);
  final negative = value.isNegative && config.allowNegative;
  final target = value.scale > r.maxFraction
      ? r.maxFraction
      : (value.scale < r.minFraction ? r.minFraction : value.scale);
  final parts = _digitsAtFraction(value, target);
  return _assemble(parts.$1, parts.$2, negative, r);
}

/// Tolerantly parses user [text] into a [MoneyValue], or null when it carries
/// no digits.
MoneyValue? parseMoney(String text, MoneyConfig config) =>
    _parse(text, _resolve(config), config).value;

/// Whether [ch] is a significant character (digit, decimal mark or sign) for
/// the given [config]. Grouping separators, the currency symbol and spaces are
/// not significant. Used to implement separator-aware backspace.
bool isMoneySignificant(String ch, MoneyConfig config) {
  if (ch.isEmpty) return false;
  return _isSignificant(ch, _resolve(config));
}

/// Applies a live edit using the significant-character caret algorithm.
MoneyEditResult applyMoneyEdit(String rawText, int caret, MoneyConfig config) {
  final r = _resolve(config);
  final safeCaret = caret < 0 ? 0 : (caret > rawText.length ? rawText.length : caret);
  final sigLeft = _countSignificant(rawText.substring(0, safeCaret), r);
  final parsed = _parse(rawText, r, config);

  if (parsed.value != null) {
    if (config.max != null && parsed.value! > config.max!) {
      return const MoneyEditResult.rejected();
    }
    if (config.min != null && parsed.value! < config.min!) {
      return const MoneyEditResult.rejected();
    }
  }

  final formatted = _formatForEditing(parsed, r);
  var newCaret = 0;
  var seen = 0;
  while (newCaret < formatted.length && seen < sigLeft) {
    if (_isSignificant(formatted[newCaret], r)) seen++;
    newCaret++;
  }
  return MoneyEditResult(
    text: formatted,
    selection: newCaret,
    value: parsed.value,
  );
}

// --------------------------------------------------------------------------
// Internals
// --------------------------------------------------------------------------

final Map<String, _Resolved> _cache = {};

_Resolved _resolve(MoneyConfig config) =>
    _cache.putIfAbsent(config._cacheKey, () => _buildResolved(config));

_Resolved _buildResolved(MoneyConfig config) {
  final requested = config.locale ?? Intl.getCurrentLocale();
  final resolved =
      Intl.verifiedLocale(requested, numberFormatSymbols.containsKey) ??
          Intl.verifiedLocale('en_US', numberFormatSymbols.containsKey) ??
          'en_US';
  final NumberSymbols sym = numberFormatSymbols[resolved] as NumberSymbols;
  final isCurrency = config.currency != null;

  var symbol = '';
  int? currencyFraction;
  if (isCurrency) {
    final nf = config.currencySymbol != null
        ? NumberFormat.currency(
            locale: resolved,
            name: config.currency,
            symbol: config.currencySymbol,
          )
        : NumberFormat.simpleCurrency(locale: resolved, name: config.currency);
    symbol = nf.currencySymbol;
    currencyFraction = nf.decimalDigits;
  }

  final pattern = isCurrency ? sym.CURRENCY_PATTERN : sym.DECIMAL_PATTERN;
  final info = _parsePattern(pattern);

  final int minFraction;
  final int maxFraction;
  if (config.fractionDigits != null) {
    minFraction = maxFraction = config.fractionDigits!;
  } else if (isCurrency) {
    minFraction = maxFraction = currencyFraction ?? 2;
  } else {
    minFraction = 0;
    maxFraction = info.maxFraction > 6 ? info.maxFraction : 6;
  }

  var posPrefix = _substitute(info.posPrefix, symbol, sym.MINUS_SIGN);
  var posSuffix = _substitute(info.posSuffix, symbol, sym.MINUS_SIGN);
  var negPrefix = _substitute(info.negPrefix, symbol, sym.MINUS_SIGN);
  var negSuffix = _substitute(info.negSuffix, symbol, sym.MINUS_SIGN);

  if (isCurrency && config.symbolPosition != null) {
    if (config.symbolPosition == SymbolPosition.prefix) {
      posPrefix = symbol;
      posSuffix = '';
      negPrefix = '${sym.MINUS_SIGN}$symbol';
      negSuffix = '';
    } else {
      posPrefix = '';
      posSuffix = ' $symbol';
      negPrefix = sym.MINUS_SIGN;
      negSuffix = ' $symbol';
    }
  }

  return _Resolved(
    groupSep: sym.GROUP_SEP,
    decimalSep: sym.DECIMAL_SEP,
    minusSign: sym.MINUS_SIGN,
    zeroDigitCode: sym.ZERO_DIGIT.codeUnitAt(0),
    primaryGrouping: config.groupingEnabled ? info.primaryGrouping : 0,
    secondaryGrouping: config.groupingEnabled ? info.secondaryGrouping : 0,
    minFraction: minFraction,
    maxFraction: maxFraction,
    posPrefix: posPrefix,
    posSuffix: posSuffix,
    negPrefix: negPrefix,
    negSuffix: negSuffix,
  );
}

String _substitute(String affix, String symbol, String minusSign) => affix
    .replaceAll(RegExp('¤+'), symbol)
    .replaceAll('-', minusSign);

class _Resolved {
  _Resolved({
    required this.groupSep,
    required this.decimalSep,
    required this.minusSign,
    required this.zeroDigitCode,
    required this.primaryGrouping,
    required this.secondaryGrouping,
    required this.minFraction,
    required this.maxFraction,
    required this.posPrefix,
    required this.posSuffix,
    required this.negPrefix,
    required this.negSuffix,
  });

  final String groupSep;
  final String decimalSep;
  final String minusSign;
  final int zeroDigitCode;
  final int primaryGrouping;
  final int secondaryGrouping;
  final int minFraction;
  final int maxFraction;
  final String posPrefix;
  final String posSuffix;
  final String negPrefix;
  final String negSuffix;
}

class _PatternInfo {
  _PatternInfo({
    required this.posPrefix,
    required this.posSuffix,
    required this.negPrefix,
    required this.negSuffix,
    required this.primaryGrouping,
    required this.secondaryGrouping,
    required this.minFraction,
    required this.maxFraction,
  });

  final String posPrefix;
  final String posSuffix;
  final String negPrefix;
  final String negSuffix;
  final int primaryGrouping;
  final int secondaryGrouping;
  final int minFraction;
  final int maxFraction;
}

final RegExp _coreChar = RegExp(r'[#0.,]');

_PatternInfo _parsePattern(String pattern) {
  final parts = pattern.split(';');
  final pos = _parseSub(parts[0]);
  String negPrefix;
  String negSuffix;
  if (parts.length > 1) {
    final neg = _parseSub(parts[1]);
    negPrefix = neg.prefix;
    negSuffix = neg.suffix;
  } else {
    negPrefix = '-${pos.prefix}';
    negSuffix = pos.suffix;
  }
  return _PatternInfo(
    posPrefix: pos.prefix,
    posSuffix: pos.suffix,
    negPrefix: negPrefix,
    negSuffix: negSuffix,
    primaryGrouping: pos.primaryGrouping,
    secondaryGrouping: pos.secondaryGrouping,
    minFraction: pos.minFraction,
    maxFraction: pos.maxFraction,
  );
}

class _Sub {
  _Sub(this.prefix, this.suffix, this.primaryGrouping, this.secondaryGrouping,
      this.minFraction, this.maxFraction);
  final String prefix;
  final String suffix;
  final int primaryGrouping;
  final int secondaryGrouping;
  final int minFraction;
  final int maxFraction;
}

_Sub _parseSub(String sub) {
  var start = -1;
  var end = -1;
  for (var i = 0; i < sub.length; i++) {
    if (_coreChar.hasMatch(sub[i])) {
      if (start < 0) start = i;
      end = i;
    }
  }
  if (start < 0) return _Sub(sub, '', 0, 0, 0, 0);
  final prefix = sub.substring(0, start);
  final suffix = sub.substring(end + 1);
  final core = sub.substring(start, end + 1);
  final dot = core.indexOf('.');
  final intCore = dot < 0 ? core : core.substring(0, dot);
  final fracCore = dot < 0 ? '' : core.substring(dot + 1);

  var minFraction = 0;
  var maxFraction = 0;
  for (final ch in fracCore.split('')) {
    if (ch == '0') {
      minFraction++;
      maxFraction++;
    } else if (ch == '#') {
      maxFraction++;
    }
  }

  var primary = 0;
  var secondary = 0;
  final commas = <int>[];
  for (var i = 0; i < intCore.length; i++) {
    if (intCore[i] == ',') commas.add(i);
  }
  if (commas.isNotEmpty) {
    final last = commas.last;
    primary = _countDigits(intCore.substring(last + 1));
    if (commas.length > 1) {
      secondary =
          _countDigits(intCore.substring(commas[commas.length - 2] + 1, last));
    } else {
      secondary = primary;
    }
  }
  return _Sub(prefix, suffix, primary, secondary, minFraction, maxFraction);
}

int _countDigits(String s) {
  var n = 0;
  for (final ch in s.split('')) {
    if (ch == '#' || ch == '0') n++;
  }
  return n;
}

class _ParseResult {
  _ParseResult({
    required this.intDigits,
    required this.fracDigits,
    required this.hasDecimal,
    required this.negative,
    required this.value,
  });
  final String intDigits;
  final String fracDigits;
  final bool hasDecimal;
  final bool negative;
  final MoneyValue? value;
}

_ParseResult _parse(String text, _Resolved r, MoneyConfig config) {
  var negative = false;
  var hasDecimal = false;
  final intBuf = StringBuffer();
  final fracBuf = StringBuffer();

  for (final ch in text.split('')) {
    final cu = ch.codeUnitAt(0);
    if (cu >= 0x30 && cu <= 0x39) {
      _appendDigit(intBuf, fracBuf, hasDecimal, String.fromCharCode(cu));
      continue;
    }
    if (cu >= r.zeroDigitCode && cu <= r.zeroDigitCode + 9) {
      _appendDigit(intBuf, fracBuf, hasDecimal,
          String.fromCharCode(0x30 + (cu - r.zeroDigitCode)));
      continue;
    }
    if ((ch == '-' || ch == r.minusSign || ch == '(') && config.allowNegative) {
      negative = true;
      continue;
    }
    if (ch == '+') continue;
    if (_isDecimalMark(ch, r) && !hasDecimal && r.maxFraction > 0) {
      hasDecimal = true;
      continue;
    }
    // Anything else (grouping separators, currency symbol, spaces) is ignored.
  }

  var fracDigits = fracBuf.toString();
  if (fracDigits.length > r.maxFraction) {
    fracDigits = fracDigits.substring(0, r.maxFraction);
  }
  final intDigits = intBuf.toString();

  MoneyValue? value;
  if (intDigits.isNotEmpty || fracDigits.isNotEmpty) {
    final combined = '${intDigits.isEmpty ? '0' : intDigits}$fracDigits';
    var minor = BigInt.parse(combined);
    if (negative) minor = -minor;
    value = MoneyValue(minor, fracDigits.length);
  }

  return _ParseResult(
    intDigits: intDigits,
    fracDigits: fracDigits,
    hasDecimal: hasDecimal && r.maxFraction > 0,
    negative: negative,
    value: value,
  );
}

void _appendDigit(
    StringBuffer intBuf, StringBuffer fracBuf, bool hasDecimal, String d) {
  if (hasDecimal) {
    fracBuf.write(d);
  } else {
    intBuf.write(d);
  }
}

bool _isDecimalMark(String ch, _Resolved r) {
  if (ch == r.decimalSep) return true;
  if (ch == '.') return r.groupSep != '.';
  return false;
}

String _formatForEditing(_ParseResult parsed, _Resolved r) {
  if (parsed.intDigits.isEmpty && parsed.fracDigits.isEmpty) {
    if (parsed.hasDecimal) {
      return _assemble('0', '', parsed.negative, r, partialDecimal: true);
    }
    return parsed.negative ? r.minusSign : '';
  }
  var intDigits = parsed.intDigits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (intDigits.isEmpty) intDigits = '0';
  return _assemble(
    intDigits,
    parsed.fracDigits,
    parsed.negative,
    r,
    partialDecimal: parsed.hasDecimal && parsed.fracDigits.isEmpty,
  );
}

String _assemble(String intDigits, String fracDigits, bool negative,
    _Resolved r,
    {bool partialDecimal = false}) {
  final grouped = _group(intDigits, r);
  var body = grouped;
  if (fracDigits.isNotEmpty) {
    body = '$grouped${r.decimalSep}$fracDigits';
  } else if (partialDecimal) {
    body = '$grouped${r.decimalSep}';
  }
  body = _localizeDigits(body, r.zeroDigitCode);
  final prefix = negative ? r.negPrefix : r.posPrefix;
  final suffix = negative ? r.negSuffix : r.posSuffix;
  return '$prefix$body$suffix';
}

String _group(String intDigits, _Resolved r) {
  if (r.primaryGrouping <= 0 || intDigits.length <= r.primaryGrouping) {
    return intDigits;
  }
  final chunks = <String>[];
  var pos = intDigits.length;
  var first = true;
  while (pos > 0) {
    final size = first ? r.primaryGrouping : r.secondaryGrouping;
    final start = (pos - size) < 0 ? 0 : pos - size;
    chunks.insert(0, intDigits.substring(start, pos));
    pos = start;
    first = false;
    if (size <= 0) break;
  }
  return chunks.join(r.groupSep);
}

String _localizeDigits(String ascii, int zeroCode) {
  if (zeroCode == 0x30) return ascii;
  final sb = StringBuffer();
  for (final cu in ascii.codeUnits) {
    if (cu >= 0x30 && cu <= 0x39) {
      sb.writeCharCode(zeroCode + (cu - 0x30));
    } else {
      sb.writeCharCode(cu);
    }
  }
  return sb.toString();
}

(String, String) _digitsAtFraction(MoneyValue value, int target) {
  final rescaled = value.rescale(target);
  var digits = rescaled.minorUnits.abs().toString();
  if (target == 0) return (digits, '');
  if (digits.length <= target) {
    digits = digits.padLeft(target + 1, '0');
  }
  final cut = digits.length - target;
  return (digits.substring(0, cut), digits.substring(cut));
}

int _countSignificant(String text, _Resolved r) {
  var n = 0;
  for (final ch in text.split('')) {
    if (_isSignificant(ch, r)) n++;
  }
  return n;
}

bool _isSignificant(String ch, _Resolved r) {
  final cu = ch.codeUnitAt(0);
  if (cu >= 0x30 && cu <= 0x39) return true;
  if (cu >= r.zeroDigitCode && cu <= r.zeroDigitCode + 9) return true;
  if (ch == r.groupSep) return false;
  if (ch == r.decimalSep) return true;
  if (ch == '.') return r.groupSep != '.';
  if (ch == '-' || ch == '+' || ch == r.minusSign) return true;
  return false;
}
