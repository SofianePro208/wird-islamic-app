import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/arabic_normalizer.dart';

/// Supported currencies for offline Zakat calculation, defaulting to DZD.
enum ZakatCurrency {
  dzd(code: 'DZD', labelAr: 'الدينار الجزائري', symbol: 'د.ج'),
  sar(code: 'SAR', labelAr: 'الريال السعودي', symbol: 'ر.س'),
  aed(code: 'AED', labelAr: 'الدرهم الإماراتي', symbol: 'د.إ'),
  egp(code: 'EGP', labelAr: 'الجنيه المصري', symbol: 'ج.م'),
  mad(code: 'MAD', labelAr: 'الدرهم المغربي', symbol: 'د.م'),
  tnd(code: 'TND', labelAr: 'الدينار التونسي', symbol: 'د.ت'),
  usd(code: 'USD', labelAr: 'الدولار الأمريكي', symbol: r'$'),
  eur(code: 'EUR', labelAr: 'اليورو', symbol: '€'),
  gbp(code: 'GBP', labelAr: 'الجنيه الإسترليني', symbol: '£');

  const ZakatCurrency({
    required this.code,
    required this.labelAr,
    required this.symbol,
  });

  final String code;
  final String labelAr;
  final String symbol;

  static ZakatCurrency fromCode(String? code) {
    return ZakatCurrency.values.firstWhere(
      (c) => c.code == code,
      orElse: () => ZakatCurrency.dzd,
    );
  }
}

/// Nisab benchmark standard used to determine whether Zakat is obligatory.
enum NisabStandard {
  gold(labelAr: 'نصاب الذهب (85 غ عيار 24)', grams: 85.0),
  silver(labelAr: 'نصاب الفضة (595 غ)', grams: 595.0);

  const NisabStandard({required this.labelAr, required this.grams});

  final String labelAr;
  final double grams;

  static NisabStandard fromName(String? name) {
    return NisabStandard.values.firstWhere(
      (s) => s.name == name,
      orElse: () => NisabStandard.gold,
    );
  }
}

/// Parsed amount result surfacing invalid or negative user entries cleanly.
@immutable
final class ParsedAmount {
  const ParsedAmount({required this.value, this.errorMessage});

  final double value;
  final String? errorMessage;

  bool get isValid => errorMessage == null;
}

/// Input parameters for a single Zakat calculation pass.
@immutable
final class ZakatInput {
  const ZakatInput({
    this.cash = 0,
    this.gold24Grams = 0,
    this.gold21Grams = 0,
    this.gold18Grams = 0,
    this.silverGrams = 0,
    this.tradeAndStocks = 0,
    this.debts = 0,
    this.goldPricePerGram24 = 0,
    this.silverPricePerGram = 0,
    this.currency = ZakatCurrency.dzd,
    this.nisabStandard = NisabStandard.gold,
  });

  final double cash;
  final double gold24Grams;
  final double gold21Grams;
  final double gold18Grams;
  final double silverGrams;
  final double tradeAndStocks;
  final double debts;
  final double goldPricePerGram24;
  final double silverPricePerGram;
  final ZakatCurrency currency;
  final NisabStandard nisabStandard;
}

/// Single transparent line item in the Zakat calculation breakdown.
@immutable
final class ZakatBreakdownStep {
  const ZakatBreakdownStep({
    required this.label,
    required this.value,
    this.isSubtraction = false,
  });

  final String label;
  final double value;
  final bool isSubtraction;
}

/// Output of [ZakatCalculator.compute].
@immutable
final class ZakatResult {
  const ZakatResult({
    required this.gold24From21Grams,
    required this.gold24From18Grams,
    required this.pureGoldEquivalentGrams,
    required this.goldValue,
    required this.silverValue,
    required this.grossAssets,
    required this.deductedDebts,
    required this.netZakatablePool,
    required this.nisabValue,
    required this.hasValidNisabPrice,
    required this.meetsNisab,
    required this.zakatDue,
    required this.steps,
  });

  final double gold24From21Grams;
  final double gold24From18Grams;
  final double pureGoldEquivalentGrams;
  final double goldValue;
  final double silverValue;
  final double grossAssets;
  final double deductedDebts;
  final double netZakatablePool;
  final double nisabValue;
  final bool hasValidNisabPrice;
  final bool meetsNisab;
  final double zakatDue;
  final List<ZakatBreakdownStep> steps;
}

/// Persisted Zakat preferences (currency, Nisab benchmark, last gram prices).
@immutable
final class ZakatSavedSettings {
  const ZakatSavedSettings({
    this.currency = ZakatCurrency.dzd,
    this.nisabStandard = NisabStandard.gold,
    this.goldPricePerGram24 = 0,
    this.silverPricePerGram = 0,
  });

  final ZakatCurrency currency;
  final NisabStandard nisabStandard;
  final double goldPricePerGram24;
  final double silverPricePerGram;

  ZakatSavedSettings copyWith({
    ZakatCurrency? currency,
    NisabStandard? nisabStandard,
    double? goldPricePerGram24,
    double? silverPricePerGram,
  }) {
    return ZakatSavedSettings(
      currency: currency ?? this.currency,
      nisabStandard: nisabStandard ?? this.nisabStandard,
      goldPricePerGram24: goldPricePerGram24 ?? this.goldPricePerGram24,
      silverPricePerGram: silverPricePerGram ?? this.silverPricePerGram,
    );
  }
}

/// Pure offline Zakat calculation engine.
abstract final class ZakatCalculator {
  static const double goldNisabGrams = 85.0;
  static const double silverNisabGrams = 595.0;
  static const double zakatRate = 0.025;
  static const double _epsilon = 1e-6;

  static double _safe(double value) {
    if (value.isNaN || value.isInfinite || value < 0) {
      return 0;
    }
    return value;
  }

  /// Parses an Arabic-Indic or Western numeric string safely.
  static ParsedAmount parseAmount(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const ParsedAmount(value: 0);
    }
    var normalized = ArabicNormalizer.toWesternDigits(trimmed);
    normalized = normalized.replaceAll('٬', '').replaceAll('٫', '.');
    normalized = normalized.replaceAll(' ', '');
    if (normalized.contains(',') && !normalized.contains('.')) {
      final parts = normalized.split(',');
      normalized = parts.length == 2 && parts[1].length <= 2
          ? normalized.replaceAll(',', '.')
          : normalized.replaceAll(',', '');
    } else {
      normalized = normalized.replaceAll(',', '');
    }
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return const ParsedAmount(
        value: 0,
        errorMessage: 'أدخل رقماً صحيحاً فقط',
      );
    }
    if (parsed < 0) {
      return const ParsedAmount(
        value: 0,
        errorMessage: 'لا يُسمح بالقيم السالبة',
      );
    }
    return ParsedAmount(value: parsed);
  }

  /// Computes full Zakat obligations and step-by-step transparent breakdown.
  static ZakatResult compute(ZakatInput input) {
    final cash = _safe(input.cash);
    final g24 = _safe(input.gold24Grams);
    final g21 = _safe(input.gold21Grams);
    final g18 = _safe(input.gold18Grams);
    final silverG = _safe(input.silverGrams);
    final trade = _safe(input.tradeAndStocks);
    final debts = _safe(input.debts);
    final goldPrice = _safe(input.goldPricePerGram24);
    final silverPrice = _safe(input.silverPricePerGram);

    final eqFrom21 = g21 * (21.0 / 24.0);
    final eqFrom18 = g18 * (18.0 / 24.0);
    final pureGoldGrams = g24 + eqFrom21 + eqFrom18;

    final goldValue = pureGoldGrams * goldPrice;
    final silverValue = silverG * silverPrice;
    final grossAssets = cash + goldValue + silverValue + trade;
    final netPool = (grossAssets - debts) < 0 ? 0.0 : (grossAssets - debts);

    final nisabValue = input.nisabStandard == NisabStandard.gold
        ? goldNisabGrams * goldPrice
        : silverNisabGrams * silverPrice;

    final hasValidNisabPrice = nisabValue > _epsilon;
    final meetsNisab = hasValidNisabPrice && (netPool + _epsilon >= nisabValue);
    final zakatDue = meetsNisab ? netPool * zakatRate : 0.0;

    final steps = <ZakatBreakdownStep>[
      if (cash > 0)
        ZakatBreakdownStep(label: 'النقود والمدخرات البنكية', value: cash),
      if (goldValue > 0)
        ZakatBreakdownStep(
          label:
              'قيمة الذهب (${pureGoldGrams.toStringAsFixed(2)} غ مكافئ عيار 24)',
          value: goldValue,
        ),
      if (silverValue > 0)
        ZakatBreakdownStep(
          label: 'قيمة الفضة (${silverG.toStringAsFixed(2)} غ)',
          value: silverValue,
        ),
      if (trade > 0)
        ZakatBreakdownStep(label: 'عروض التجارة والأسهم', value: trade),
      if (debts > 0)
        ZakatBreakdownStep(
          label: 'الديون المستحقة عليك حالياً',
          value: debts,
          isSubtraction: true,
        ),
    ];

    return ZakatResult(
      gold24From21Grams: eqFrom21,
      gold24From18Grams: eqFrom18,
      pureGoldEquivalentGrams: pureGoldGrams,
      goldValue: goldValue,
      silverValue: silverValue,
      grossAssets: grossAssets,
      deductedDebts: debts,
      netZakatablePool: netPool,
      nisabValue: nisabValue,
      hasValidNisabPrice: hasValidNisabPrice,
      meetsNisab: meetsNisab,
      zakatDue: zakatDue,
      steps: steps,
    );
  }

  static String formatMoney(
    double amount,
    ZakatCurrency currency, {
    bool useArabicDigits = false,
  }) {
    final formatter = NumberFormat('#,##0.00', 'en_US');
    final formatted = formatter.format(amount);
    final localized = useArabicDigits
        ? ArabicNormalizer.toArabicDigits(formatted)
        : formatted;
    return '$localized ${currency.symbol}';
  }
}
