import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controller.dart';
import 'engine.dart';
import 'money_value.dart';

/// A batteries-included, locale-aware money / number text field.
///
/// For the common case just give it a [config] and listen with [onChanged]:
///
/// ```dart
/// MoneyField(
///   config: const MoneyConfig(locale: 'de-DE', currency: 'EUR'),
///   onChanged: (value) => print(value?.decimalString),
/// )
/// ```
///
/// For more control, supply your own [MoneyEditingController], or drop down to
/// [MoneyInputFormatter] on a plain `TextField`.
class MoneyField extends StatefulWidget {
  const MoneyField({
    super.key,
    this.config = const MoneyConfig(),
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.formatter = const IntlMoneyFormatter(),
    this.decoration = const InputDecoration(),
    this.style,
    this.textAlign = TextAlign.start,
    this.enabled = true,
    this.autofocus = false,
    this.readOnly = false,
    this.focusNode,
    this.textInputAction,
    this.onEditingComplete,
  });

  /// Locale and behaviour configuration. Ignored when [controller] is provided
  /// (configure the controller instead).
  final MoneyConfig config;

  /// An optional externally-owned controller. When null, the field creates and
  /// disposes its own.
  final MoneyEditingController? controller;

  /// Initial amount, used only when [controller] is null.
  final MoneyValue? initialValue;

  /// Called with the parsed amount (or null) on every edit.
  final ValueChanged<MoneyValue?>? onChanged;

  /// Called with the parsed amount when the user submits.
  final ValueChanged<MoneyValue?>? onSubmitted;

  /// Strategy used for formatting and parsing.
  final MoneyFormatter formatter;

  final InputDecoration? decoration;
  final TextStyle? style;
  final TextAlign textAlign;
  final bool enabled;
  final bool autofocus;
  final bool readOnly;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final VoidCallback? onEditingComplete;

  @override
  State<MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<MoneyField> {
  MoneyEditingController? _internal;

  MoneyEditingController get _controller => widget.controller ?? _internal!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internal = MoneyEditingController(
        config: widget.config,
        value: widget.initialValue,
        formatter: widget.formatter,
      );
    }
  }

  @override
  void didUpdateWidget(covariant MoneyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null && widget.config != oldWidget.config) {
      _internal?.config = widget.config;
    }
  }

  @override
  void dispose() {
    _internal?.dispose();
    super.dispose();
  }

  MoneyConfig get _effectiveConfig =>
      widget.controller?.config ?? widget.config;

  @override
  Widget build(BuildContext context) {
    final config = _effectiveConfig;
    return TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      decoration: widget.decoration,
      style: widget.style,
      textAlign: widget.textAlign,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      readOnly: widget.readOnly,
      textInputAction: widget.textInputAction,
      onEditingComplete: widget.onEditingComplete,
      keyboardType: TextInputType.numberWithOptions(
        decimal: true,
        signed: config.allowNegative,
      ),
      inputFormatters: <TextInputFormatter>[_controller.inputFormatter],
      onChanged: (_) => widget.onChanged?.call(_controller.moneyValue),
      onSubmitted: (_) => widget.onSubmitted?.call(_controller.moneyValue),
    );
  }
}
