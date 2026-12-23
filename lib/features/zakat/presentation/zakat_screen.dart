import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/wird_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/zakat_entities.dart';
import 'zakat_providers.dart';

/// Comprehensive offline Zakat calculator supporting cash, 24/21/18k gold
/// conversion, silver, trade goods/stocks, due debts deduction, persisted
/// gram prices, DZD default currency, Nisab switching, and step breakdown.
class ZakatScreen extends ConsumerStatefulWidget {
  const ZakatScreen({super.key});

  @override
  ConsumerState<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends ConsumerState<ZakatScreen> {
  late final TextEditingController _goldPriceController;
  late final TextEditingController _silverPriceController;
  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _gold24Controller = TextEditingController();
  final TextEditingController _gold21Controller = TextEditingController();
  final TextEditingController _gold18Controller = TextEditingController();
  final TextEditingController _silverController = TextEditingController();
  final TextEditingController _tradeController = TextEditingController();
  final TextEditingController _debtsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final saved = ref.read(zakatSettingsProvider);
    _goldPriceController = TextEditingController(
      text: saved.goldPricePerGram24 > 0
          ? _trimTrailingZeros(saved.goldPricePerGram24)
          : '',
    );
    _silverPriceController = TextEditingController(
      text: saved.silverPricePerGram > 0
          ? _trimTrailingZeros(saved.silverPricePerGram)
          : '',
    );
  }

  @override
  void dispose() {
    _goldPriceController.dispose();
    _silverPriceController.dispose();
    _cashController.dispose();
    _gold24Controller.dispose();
    _gold21Controller.dispose();
    _gold18Controller.dispose();
    _silverController.dispose();
    _tradeController.dispose();
    _debtsController.dispose();
    super.dispose();
  }

  static String _trimTrailingZeros(double v) {
    final s = v.toStringAsFixed(2);
    if (s.endsWith('.00')) {
      return s.substring(0, s.length - 3);
    }
    if (s.endsWith('0')) {
      return s.substring(0, s.length - 1);
    }
    return s;
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('إعادة تعيين الحقول؟'),
        content: const Text(
          'سيتم تفريغ مبالغ النقود والأوزان والديون مع الإبقاء على العملة وسعر الغرام المحفوظ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() {
      _cashController.clear();
      _gold24Controller.clear();
      _gold21Controller.clear();
      _gold18Controller.clear();
      _silverController.clear();
      _tradeController.clear();
      _debtsController.clear();
    });
  }

  Future<void> _copySummary({
    required ZakatResult result,
    required ZakatSavedSettings settings,
    required bool useArabicDigits,
  }) async {
    String fmt(double v) => ZakatCalculator.formatMoney(
      v,
      settings.currency,
      useArabicDigits: useArabicDigits,
    );
    final statusText = !result.hasValidNisabPrice
        ? 'لم يُحدد سعر الغرام لحساب النصاب'
        : result.meetsNisab
        ? 'بلغ النصاب وتجب الزكاة'
        : 'لم يبلغ النصاب';
    final buffer = StringBuffer()
      ..writeln('ملخص حساب الزكاة — تطبيق وِرد')
      ..writeln('المعيار: ${settings.nisabStandard.labelAr}')
      ..writeln('صافي الوعاء الزكوي: ${fmt(result.netZakatablePool)}')
      ..writeln('قيمة النصاب: ${fmt(result.nisabValue)}')
      ..writeln('الحالة: $statusText')
      ..write('الزكاة الواجبة (2.5%): ${fmt(result.zakatDue)}');
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم نسخ ملخص حساب الزكاة.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = context.wirdColors;
    final settings = ref.watch(zakatSettingsProvider);
    final useArabicDigits = ref.watch(
      userPreferencesProvider.select((p) => p.useArabicDigits),
    );

    final goldPriceParsed = ZakatCalculator.parseAmount(
      _goldPriceController.text,
    );
    final silverPriceParsed = ZakatCalculator.parseAmount(
      _silverPriceController.text,
    );
    final cashParsed = ZakatCalculator.parseAmount(_cashController.text);
    final gold24Parsed = ZakatCalculator.parseAmount(_gold24Controller.text);
    final gold21Parsed = ZakatCalculator.parseAmount(_gold21Controller.text);
    final gold18Parsed = ZakatCalculator.parseAmount(_gold18Controller.text);
    final silverParsed = ZakatCalculator.parseAmount(_silverController.text);
    final tradeParsed = ZakatCalculator.parseAmount(_tradeController.text);
    final debtsParsed = ZakatCalculator.parseAmount(_debtsController.text);

    final result = ZakatCalculator.compute(
      ZakatInput(
        cash: cashParsed.value,
        gold24Grams: gold24Parsed.value,
        gold21Grams: gold21Parsed.value,
        gold18Grams: gold18Parsed.value,
        silverGrams: silverParsed.value,
        tradeAndStocks: tradeParsed.value,
        debts: debtsParsed.value,
        goldPricePerGram24: goldPriceParsed.value,
        silverPricePerGram: silverPriceParsed.value,
        currency: settings.currency,
        nisabStandard: settings.nisabStandard,
      ),
    );

    String fmtMoney(double v) => ZakatCalculator.formatMoney(
      v,
      settings.currency,
      useArabicDigits: useArabicDigits,
    );

    String fmtGrams(double v) {
      final str = v.toStringAsFixed(2);
      final localized = useArabicDigits
          ? ArabicNormalizer.toArabicDigits(str)
          : str;
      return '$localized غ';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('حاسبة الزكاة'),
        actions: [
          IconButton(
            tooltip: 'إعادة تعيين الحقول',
            onPressed: () => unawaited(_confirmReset()),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          _ResultSummaryCard(
            result: result,
            settings: settings,
            fmtMoney: fmtMoney,
            onCopy: () => unawaited(
              _copySummary(
                result: result,
                settings: settings,
                useArabicDigits: useArabicDigits,
              ),
            ),
            ext: ext,
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'العملة ومعيار النصاب'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<ZakatCurrency>(
                    initialValue: settings.currency,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'العملة',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    items: ZakatCurrency.values
                        .map(
                          (c) => DropdownMenuItem<ZakatCurrency>(
                            value: c,
                            child: Text(
                              '${c.labelAr} (${c.symbol})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (currency) {
                      if (currency != null) {
                        unawaited(
                          ref
                              .read(zakatSettingsProvider.notifier)
                              .setCurrency(currency),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Text('معيار النصاب', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final standard in NisabStandard.values)
                        ChoiceChip(
                          label: Text(standard.labelAr),
                          selected: settings.nisabStandard == standard,
                          onSelected: (_) => unawaited(
                            ref
                                .read(zakatSettingsProvider.notifier)
                                .setNisabStandard(standard),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _AmountField(
                    controller: _goldPriceController,
                    label:
                        'سعر غرام الذهب عيار 24 (${settings.currency.symbol})',
                    hint: 'مثال: 13500',
                    icon: Icons.diamond_outlined,
                    errorText: goldPriceParsed.errorMessage,
                    onChanged: (v) {
                      setState(() {});
                      final parsed = ZakatCalculator.parseAmount(v);
                      if (parsed.isValid) {
                        unawaited(
                          ref
                              .read(zakatSettingsProvider.notifier)
                              .setGoldPrice(parsed.value),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  _AmountField(
                    controller: _silverPriceController,
                    label: 'سعر غرام الفضة (${settings.currency.symbol})',
                    hint: 'مثال: 180',
                    icon: Icons.toll_outlined,
                    errorText: silverPriceParsed.errorMessage,
                    onChanged: (v) {
                      setState(() {});
                      final parsed = ZakatCalculator.parseAmount(v);
                      if (parsed.isValid) {
                        unawaited(
                          ref
                              .read(zakatSettingsProvider.notifier)
                              .setSilverPrice(parsed.value),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'تُحفظ أسعار الغرام محلياً على جهازك للاستخدام دون إنترنت.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'الأصول والأموال الزكوية'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AmountField(
                    controller: _cashController,
                    label:
                        'النقود والمدخرات البنكية (${settings.currency.symbol})',
                    hint: '0',
                    icon: Icons.account_balance_wallet_outlined,
                    errorText: cashParsed.errorMessage,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  _AmountField(
                    controller: _tradeController,
                    label: 'عروض التجارة والأسهم (${settings.currency.symbol})',
                    hint: '0',
                    icon: Icons.storefront_outlined,
                    errorText: tradeParsed.errorMessage,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const WirdSectionHeader(title: 'الذهب والفضة (بالغرام)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AmountField(
                    controller: _gold24Controller,
                    label: 'الذهب عيار 24 (غرام)',
                    hint: '0',
                    icon: Icons.scale_outlined,
                    errorText: gold24Parsed.errorMessage,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  _AmountField(
                    controller: _gold21Controller,
                    label: 'الذهب عيار 21 (غرام)',
                    hint: '0',
                    icon: Icons.scale_outlined,
                    errorText: gold21Parsed.errorMessage,
                    helperText: gold21Parsed.value > 0
                        ? 'مكافئ عيار 24: ${fmtGrams(result.gold24From21Grams)}'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  _AmountField(
                    controller: _gold18Controller,
                    label: 'الذهب عيار 18 (غرام)',
                    hint: '0',
                    icon: Icons.scale_outlined,
                    errorText: gold18Parsed.errorMessage,
                    helperText: gold18Parsed.value > 0
                        ? 'مكافئ عيار 24: ${fmtGrams(result.gold24From18Grams)}'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (result.pureGoldEquivalentGrams > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ext.goldContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'إجمالي مكافئ الذهب الصافي (عيار 24): ${fmtGrams(result.pureGoldEquivalentGrams)} • القيمة: ${fmtMoney(result.goldValue)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),
                  _AmountField(
                    controller: _silverController,
                    label: 'الفضة (غرام)',
                    hint: '0',
                    icon: Icons.circle_outlined,
                    errorText: silverParsed.errorMessage,
                    helperText: result.silverValue > 0
                        ? 'قيمة الفضة: ${fmtMoney(result.silverValue)}'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const WirdSectionHeader(title: 'الخصومات'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _AmountField(
                controller: _debtsController,
                label:
                    'الديون المستحقة عليك حالياً (${settings.currency.symbol})',
                hint: '0',
                icon: Icons.remove_circle_outline_rounded,
                errorText: debtsParsed.errorMessage,
                helperText:
                    'تُطرح الديون المستحقة حالياً من إجمالي الوعاء الزكوي.',
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const WirdSectionHeader(title: 'تفصيل خطوات الحساب'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (result.steps.isEmpty)
                    Text(
                      'أدخل مبالغك أو أوزانك أعلاه لعرض تفصيل خطوات الحساب خطوة بخطوة.',
                      style: theme.textTheme.bodySmall,
                    )
                  else ...[
                    for (final step in result.steps) ...[
                      _BreakdownRow(
                        label: step.label,
                        value: step.isSubtraction
                            ? '− ${fmtMoney(step.value)}'
                            : fmtMoney(step.value),
                        isSubtraction: step.isSubtraction,
                      ),
                      const SizedBox(height: 8),
                    ],
                    const Divider(),
                    const SizedBox(height: 8),
                    _BreakdownRow(
                      label: 'صافي الوعاء الزكوي',
                      value: fmtMoney(result.netZakatablePool),
                      isBold: true,
                    ),
                    const SizedBox(height: 6),
                    _BreakdownRow(
                      label: 'قيمة النصاب (${settings.nisabStandard.labelAr})',
                      value: fmtMoney(result.nisabValue),
                    ),
                    const SizedBox(height: 6),
                    _BreakdownRow(
                      label: 'مقدار الزكاة (2.5%)',
                      value: fmtMoney(result.zakatDue),
                      isBold: true,
                      highlight: result.meetsNisab,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'ملاحظة: تشترط الزكاة حولان الحول الهجري وبلوغ النصاب، وعند الخلاف الفقهي يُراجع أهل العلم.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultSummaryCard extends StatelessWidget {
  const _ResultSummaryCard({
    required this.result,
    required this.settings,
    required this.fmtMoney,
    required this.onCopy,
    required this.ext,
  });

  final ZakatResult result;
  final ZakatSavedSettings settings;
  final String Function(double) fmtMoney;
  final VoidCallback onCopy;
  final WirdThemeColors ext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusLabel = !result.hasValidNisabPrice
        ? 'أدخل سعر الغرام لحساب النصاب'
        : result.meetsNisab
        ? 'بلغ النصاب — تجب الزكاة'
        : 'لم يبلغ النصاب';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [ext.heroGradientStart, ext.heroGradientEnd],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: result.meetsNisab
                      ? ext.goldAccent.withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: result.meetsNisab
                        ? ext.goldAccent
                        : Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Text(
                  statusLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: result.meetsNisab ? ext.goldAccent : Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'نسخ الملخص',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'مقدار الزكاة الواجب إخراجه (2.5%)',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              fmtMoney(result.zakatDue),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _SummaryStat(
                label: 'الوعاء الصافي',
                value: fmtMoney(result.netZakatablePool),
                accent: ext.goldAccent,
              ),
              _SummaryStat(
                label: 'قيمة النصاب',
                value: fmtMoney(result.nisabValue),
                accent: ext.goldAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.78),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            color: accent,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.onChanged,
    this.errorText,
    this.helperText,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        errorText: errorText,
        helperText: helperText,
        helperMaxLines: 2,
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.isSubtraction = false,
    this.isBold = false,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool isSubtraction;
  final bool isBold;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueColor = highlight
        ? theme.colorScheme.primary
        : isSubtraction
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: isBold
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style:
                (isBold
                        ? theme.textTheme.titleSmall
                        : theme.textTheme.bodyMedium)
                    ?.copyWith(
                      color: valueColor,
                      fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
          ),
        ),
      ],
    );
  }
}
