import 'package:flutter/services.dart';

import 'engine.dart';

/// A [TextInputFormatter] that turns any `TextField` into a locale-aware money
/// or number field.
///
/// It runs the shared formatting engine on every keystroke and repositions the
/// caret with the significant-character algorithm, so the cursor never jumps on
/// mid-string edits. Backspacing a grouping separator deletes the digit before
/// it (instead of doing nothing), matching what users expect.
///
/// Use it directly for full control:
///
/// ```dart
/// TextField(
///   inputFormatters: [MoneyInputFormatter(config: MoneyConfig(currency: 'USD'))],
/// )
/// ```
class MoneyInputFormatter extends TextInputFormatter {
  const MoneyInputFormatter({
    required this.config,
    this.formatter = const IntlMoneyFormatter(),
  });

  final MoneyConfig config;
  final MoneyFormatter formatter;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text;
    var caret = newValue.selection.isValid
        ? newValue.selection.baseOffset
        : text.length;
    if (caret < 0) caret = text.length;

    // When a single insignificant char (grouping separator, symbol, space) was
    // backspaced, also remove the significant char immediately before it.
    if (newValue.selection.isCollapsed &&
        oldValue.text.length == newValue.text.length + 1) {
      final removedAt = _firstDifference(oldValue.text, newValue.text);
      if (removedAt > 0 && removedAt <= oldValue.text.length) {
        final removed = oldValue.text[removedAt - 1];
        if (!isMoneySignificant(removed, config)) {
          final dropAt = removedAt - 2;
          if (dropAt >= 0 && dropAt < text.length) {
            text = text.substring(0, dropAt) + text.substring(dropAt + 1);
            caret = dropAt;
          }
        }
      }
    }

    final result = formatter.applyEdit(text, caret, config);
    if (result.rejected) return oldValue;
    return TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.selection),
      composing: TextRange.empty,
    );
  }

  // Index just after the first differing character, scanning from the left.
  static int _firstDifference(String a, String b) {
    final n = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < n; i++) {
      if (a[i] != b[i]) return i + 1;
    }
    return n + 1;
  }
}
