import 'package:flutter/material.dart';
import 'package:locale_money_field/locale_money_field.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'locale_money_field',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D32),
        useMaterial3: true,
      ),
      home: const DemoPage(),
    );
  }
}

/// A locale showcased by the auto-running demo. [sample] is the raw key
/// sequence (using that locale's own decimal mark) the demo "types".
class _Demo {
  const _Demo(this.label, this.config, this.sample);
  final String label;
  final MoneyConfig config;
  final String sample;
}

const _demos = <_Demo>[
  _Demo('en-US / USD', MoneyConfig(locale: 'en-US', currency: 'USD'), '12345.67'),
  _Demo('de-DE / EUR', MoneyConfig(locale: 'de-DE', currency: 'EUR'), '12345,67'),
  _Demo('hi-IN / INR', MoneyConfig(locale: 'hi-IN', currency: 'INR'), '1234567.89'),
  _Demo('ar-EG / EGP', MoneyConfig(locale: 'ar-EG', currency: 'EGP'), '12345.67'),
];

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  late final MoneyEditingController _hero;
  late final MoneyEditingController _interactive;
  int _index = 0;
  bool _running = true;

  @override
  void initState() {
    super.initState();
    _hero = MoneyEditingController(config: _demos.first.config);
    _interactive = MoneyEditingController(
      config: const MoneyConfig(locale: 'en-US', currency: 'USD'),
    );
    _hero.addListener(_onChange);
    _interactive.addListener(_onChange);
    _runDemo();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _running = false;
    _hero
      ..removeListener(_onChange)
      ..dispose();
    _interactive
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  Future<void> _sleep(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> _runDemo() async {
    await _sleep(1000);
    while (_running && mounted) {
      for (var i = 0; i < _demos.length; i++) {
        if (!_running || !mounted) return;
        _hero.clear();
        setState(() => _index = i);
        _hero.config = _demos[i].config;
        await _sleep(500);
        await _type(_demos[i].sample);
        await _sleep(1400);
      }
    }
  }

  // Feeds [chars] one at a time through the real input formatter, exactly as
  // if the user were typing, so the grouping and caret behave authentically.
  Future<void> _type(String chars) async {
    for (final ch in chars.split('')) {
      if (!_running || !mounted) return;
      final old = _hero.value;
      final inserted = old.text + ch;
      _hero.value = _hero.inputFormatter.formatEditUpdate(
        old,
        TextEditingValue(
          text: inserted,
          selection: TextSelection.collapsed(offset: inserted.length),
        ),
      );
      await _sleep(240);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroValue = _hero.moneyValue?.decimalString ?? '(empty)';
    final interValue = _interactive.moneyValue?.decimalString ?? '(empty)';
    return Scaffold(
      appBar: AppBar(
        title: const Text('locale_money_field'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Live formatting across locales',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                _demos[_index].label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              MoneyField(
                controller: _hero,
                readOnly: true,
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding:
                      EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                ),
              ),
              const SizedBox(height: 8),
              Text('Parsed value: $heroValue',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 32),
              const Divider(),
              const SizedBox(height: 16),
              Text('Try it yourself', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              MoneyField(
                controller: _interactive,
                style: theme.textTheme.headlineSmall,
                decoration: const InputDecoration(
                  labelText: 'Amount (USD)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text('Parsed value: $interValue',
                  style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
