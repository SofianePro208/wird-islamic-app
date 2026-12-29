import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Auto-rotation cadence for the interactive calligraphic Ayah widget.
enum CalligraphicAyahInterval {
  min15('كل 15 دقيقة'),
  min30('كل 30 دقيقة'),
  hour1('كل ساعة'),
  hour3('كل 3 ساعات'),
  hour6('كل 6 ساعات'),
  hour12('كل 12 ساعة'),
  daily('يومياً'),
  manual('يدوي فقط');

  const CalligraphicAyahInterval(this.labelAr);
  final String labelAr;

  static CalligraphicAyahInterval fromKey(String? key) =>
      CalligraphicAyahInterval.values.firstWhere(
        (v) => v.name == key,
        orElse: () => CalligraphicAyahInterval.hour1,
      );
}

/// Offline verse source powering the interactive calligraphic Ayah widget.
enum CalligraphicAyahSource {
  curated('آيات وأدعية مختارة'),
  duas('أدعية قرآنية فقط'),
  fullQuran('كامل المصحف');

  const CalligraphicAyahSource(this.labelAr);
  final String labelAr;

  static CalligraphicAyahSource fromKey(String? key) =>
      CalligraphicAyahSource.values.firstWhere(
        (v) => v.name == key,
        orElse: () => CalligraphicAyahSource.curated,
      );
}

/// Tap behavior when the user taps the calligraphic Ayah widget on Home screen.
enum CalligraphicAyahTapAction {
  nextAyah('تغيير الآية فوراً'),
  openMushaf('فتح الآية في المصحف');

  const CalligraphicAyahTapAction(this.labelAr);
  final String labelAr;

  static CalligraphicAyahTapAction fromKey(String? key) =>
      CalligraphicAyahTapAction.values.firstWhere(
        (v) => v.name == key,
        orElse: () => CalligraphicAyahTapAction.nextAyah,
      );
}

/// Visual style preset for both Phase 26 calligraphic transparent widgets.
@immutable
final class CalligraphicWidgetPreset {
  const CalligraphicWidgetPreset({
    required this.id,
    required this.labelAr,
    required this.config,
  });

  final String id;
  final String labelAr;
  final CalligraphicWidgetConfig config;
}

/// Lightweight curated Quranic verse entry mirrored in `assets/data/calligraphic_ayahs.json`.
@immutable
final class CalligraphicAyahSample {
  const CalligraphicAyahSample({
    required this.surahId,
    required this.ayahNumber,
    required this.pageNumber,
    required this.surahNameAr,
    required this.textUthmani,
    required this.isDua,
  });

  final int surahId;
  final int ayahNumber;
  final int pageNumber;
  final String surahNameAr;
  final String textUthmani;
  final bool isDua;

  static CalligraphicAyahSample fromJson(Map<String, dynamic> json) =>
      CalligraphicAyahSample(
        surahId: (json['s'] as num?)?.toInt() ?? 1,
        ayahNumber: (json['a'] as num?)?.toInt() ?? 1,
        pageNumber: (json['p'] as num?)?.toInt() ?? 1,
        surahNameAr: (json['sn'] as String?) ?? '',
        textUthmani: (json['t'] as String?) ?? '',
        isDua: ((json['d'] as num?)?.toInt() ?? 0) == 1,
      );

  /// Built-in authentic starter samples verified directly from Tanzil v1.1 seed
  /// used immediately before async JSON loading completes in UI preview.
  static const List<CalligraphicAyahSample> fallbackSamples =
      <CalligraphicAyahSample>[
        CalligraphicAyahSample(
          surahId: 94,
          ayahNumber: 5,
          pageNumber: 596,
          surahNameAr: 'سُورَةُ الشَّرْحِ',
          textUthmani: 'فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا',
          isDua: false,
        ),
        CalligraphicAyahSample(
          surahId: 13,
          ayahNumber: 28,
          pageNumber: 252,
          surahNameAr: 'سُورَةُ الرَّعْدِ',
          textUthmani: 'أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ',
          isDua: false,
        ),
        CalligraphicAyahSample(
          surahId: 2,
          ayahNumber: 201,
          pageNumber: 31,
          surahNameAr: 'سُورَةُ البَقَرَةِ',
          textUthmani: 'وَمِنْهُم مَّن يَقُولُ رَبَّنَآ ءَاتِنَا فِى ٱلدُّنْيَا حَسَنَةً وَفِى ٱلْـَٔاخِرَةِ حَسَنَةً وَقِنَا عَذَابَ ٱلنَّارِ',
          isDua: true,
        ),
      ];
}

/// Loader and filter helper for the verified offline 199-verse widget pool.
abstract final class CalligraphicAyahPool {
  static List<CalligraphicAyahSample>? _cache;

  static List<CalligraphicAyahSample> parseJson(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['items'] as List<dynamic>? ?? const <dynamic>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(CalligraphicAyahSample.fromJson)
        .where((e) => e.textUthmani.isNotEmpty)
        .toList(growable: false);
  }

  static Future<List<CalligraphicAyahSample>> load() async {
    if (_cache != null) {
      return _cache!;
    }
    try {
      final raw = await rootBundle.loadString(
        'assets/data/calligraphic_ayahs.json',
      );
      final parsed = parseJson(raw);
      if (parsed.isNotEmpty) {
        _cache = parsed;
        return parsed;
      }
    } on Object {
      // Safe fallback to built-in authentic samples.
    }
    return CalligraphicAyahSample.fallbackSamples;
  }

  static List<CalligraphicAyahSample> filterBySource(
    List<CalligraphicAyahSample> items,
    CalligraphicAyahSource source,
  ) {
    if (source == CalligraphicAyahSource.duas) {
      final duas = items.where((e) => e.isDua).toList(growable: false);
      return duas.isNotEmpty ? duas : items;
    }
    return items;
  }
}

/// Persisted customization state shared by both Phase 26 calligraphic
/// transparent widgets (defaults to 0% transparent dark ink matching photos).
@immutable
final class CalligraphicWidgetConfig {
  const CalligraphicWidgetConfig({
    this.presetId = 'transparent_dark',
    this.bgColorArgb = 0xFFFFFFFF,
    this.opacity = 0.0,
    this.textColorArgb = 0xFF111111,
    this.accentColorArgb = 0xFF111111,
    this.scale = 1.0,
    this.paddingDp = 8,
    this.textShadowEnabled = false,
    this.ayahInterval = CalligraphicAyahInterval.hour1,
    this.ayahSource = CalligraphicAyahSource.curated,
    this.ayahTapAction = CalligraphicAyahTapAction.nextAyah,
    this.cornerRadiusDp = 20,
  });

  final String presetId;
  final int bgColorArgb;
  final double opacity;
  final int textColorArgb;
  final int accentColorArgb;
  final double scale;
  final int paddingDp;
  final bool textShadowEnabled;
  final CalligraphicAyahInterval ayahInterval;
  final CalligraphicAyahSource ayahSource;
  final CalligraphicAyahTapAction ayahTapAction;
  final int cornerRadiusDp;

  int get opacityPercent => (opacity.clamp(0.0, 1.0) * 100).round();
  int get scalePercent => (scale.clamp(0.70, 1.40) * 100).round();

  int effectiveBgColorArgb() {
    final safeOpacity = opacity.clamp(0.0, 1.0);
    final alpha = (safeOpacity * 255).round().clamp(0, 255);
    return (alpha << 24) | (bgColorArgb & 0x00FFFFFF);
  }

  /// Requested quick color swatches for calligraphic text ink.
  static const List<({String labelAr, int argb})> textColorSwatches =
      <({String labelAr, int argb})>[
        (labelAr: 'أسود', argb: 0xFF111111),
        (labelAr: 'أبيض', argb: 0xFFFFFFFF),
        (labelAr: 'ذهبي', argb: 0xFFD4AF37),
        (labelAr: 'رمادي داكن', argb: 0xFF374151),
        (labelAr: 'زمردي', argb: 0xFF0E5B4C),
      ];

  /// Six requested style presets tailored for light & dark phone wallpapers.
  static const List<CalligraphicWidgetPreset> presets =
      <CalligraphicWidgetPreset>[
        CalligraphicWidgetPreset(
          id: 'transparent_dark',
          labelAr: 'شفاف داكن',
          config: CalligraphicWidgetConfig(),
        ),
        CalligraphicWidgetPreset(
          id: 'transparent_light',
          labelAr: 'شفاف أبيض',
          config: CalligraphicWidgetConfig(
            presetId: 'transparent_light',
            bgColorArgb: 0xFF000000,
            textColorArgb: 0xFFFFFFFF,
            accentColorArgb: 0xFFFFFFFF,
            textShadowEnabled: true,
          ),
        ),
        CalligraphicWidgetPreset(
          id: 'transparent_gold',
          labelAr: 'شفاف ذهبي',
          config: CalligraphicWidgetConfig(
            presetId: 'transparent_gold',
            bgColorArgb: 0xFF000000,
            textColorArgb: 0xFFE3BE62,
            accentColorArgb: 0xFFD4AF37,
            textShadowEnabled: true,
          ),
        ),
        CalligraphicWidgetPreset(
          id: 'frosted_glass',
          labelAr: 'زجاجي ضبابي',
          config: CalligraphicWidgetConfig(
            presetId: 'frosted_glass',
            bgColorArgb: 0xFF0F2622,
            opacity: 0.34,
            textColorArgb: 0xFFFFFFFF,
            accentColorArgb: 0xFFE8CC8E,
            textShadowEnabled: true,
          ),
        ),
        CalligraphicWidgetPreset(
          id: 'dark_card',
          labelAr: 'بطاقة داكنة',
          config: CalligraphicWidgetConfig(
            presetId: 'dark_card',
            bgColorArgb: 0xFF101917,
            opacity: 0.94,
            textColorArgb: 0xFFF3F6F4,
            accentColorArgb: 0xFF72D2B4,
          ),
        ),
        CalligraphicWidgetPreset(
          id: 'warm_light_card',
          labelAr: 'بطاقة فاتحة دافئة',
          config: CalligraphicWidgetConfig(
            presetId: 'warm_light_card',
            bgColorArgb: 0xFFF6EFE2,
            opacity: 0.95,
            textColorArgb: 0xFF1A221F,
            accentColorArgb: 0xFF0E5B4C,
          ),
        ),
      ];

  CalligraphicWidgetConfig copyWith({
    String? presetId,
    int? bgColorArgb,
    double? opacity,
    int? textColorArgb,
    int? accentColorArgb,
    double? scale,
    int? paddingDp,
    bool? textShadowEnabled,
    CalligraphicAyahInterval? ayahInterval,
    CalligraphicAyahSource? ayahSource,
    CalligraphicAyahTapAction? ayahTapAction,
    int? cornerRadiusDp,
  }) {
    return CalligraphicWidgetConfig(
      presetId: presetId ?? this.presetId,
      bgColorArgb: (bgColorArgb ?? this.bgColorArgb) | 0xFF000000,
      opacity: (opacity ?? this.opacity).clamp(0.0, 1.0),
      textColorArgb: (textColorArgb ?? this.textColorArgb) | 0xFF000000,
      accentColorArgb: (accentColorArgb ?? this.accentColorArgb) | 0xFF000000,
      scale: (scale ?? this.scale).clamp(0.70, 1.40),
      paddingDp: (paddingDp ?? this.paddingDp).clamp(0, 32),
      textShadowEnabled: textShadowEnabled ?? this.textShadowEnabled,
      ayahInterval: ayahInterval ?? this.ayahInterval,
      ayahSource: ayahSource ?? this.ayahSource,
      ayahTapAction: ayahTapAction ?? this.ayahTapAction,
      cornerRadiusDp: (cornerRadiusDp ?? this.cornerRadiusDp).clamp(8, 28),
    );
  }

  Map<String, Object> toJson({bool? useArabicDigits}) => <String, Object>{
    'presetId': presetId,
    'bgColorArgb': bgColorArgb | 0xFF000000,
    'opacity': opacity.clamp(0.0, 1.0),
    'textColorArgb': textColorArgb | 0xFF000000,
    'accentColorArgb': accentColorArgb | 0xFF000000,
    'scale': scale.clamp(0.70, 1.40),
    'paddingDp': paddingDp.clamp(0, 32),
    'textShadowEnabled': textShadowEnabled,
    'ayahInterval': ayahInterval.name,
    'ayahSource': ayahSource.name,
    'ayahTapAction': ayahTapAction.name,
    'cornerRadiusDp': cornerRadiusDp.clamp(8, 28),
    'useArabicDigits': ?useArabicDigits,
  };

  String toEncodedJson() => jsonEncode(toJson());

  static CalligraphicWidgetConfig fromEncodedJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const CalligraphicWidgetConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const CalligraphicWidgetConfig();
      }
      return CalligraphicWidgetConfig(
        presetId: (decoded['presetId'] as String?) ?? 'transparent_dark',
        bgColorArgb:
            ((decoded['bgColorArgb'] as num?)?.toInt() ?? 0xFFFFFFFF) |
            0xFF000000,
        opacity: ((decoded['opacity'] as num?)?.toDouble() ?? 0.0).clamp(
          0.0,
          1.0,
        ),
        textColorArgb:
            ((decoded['textColorArgb'] as num?)?.toInt() ?? 0xFF111111) |
            0xFF000000,
        accentColorArgb:
            ((decoded['accentColorArgb'] as num?)?.toInt() ?? 0xFF111111) |
            0xFF000000,
        scale: ((decoded['scale'] as num?)?.toDouble() ?? 1.0).clamp(
          0.70,
          1.40,
        ),
        paddingDp: ((decoded['paddingDp'] as num?)?.toInt() ?? 8).clamp(0, 32),
        textShadowEnabled: decoded['textShadowEnabled'] is bool
            ? decoded['textShadowEnabled'] as bool
            : false,
        ayahInterval: CalligraphicAyahInterval.fromKey(
          decoded['ayahInterval'] as String?,
        ),
        ayahSource: CalligraphicAyahSource.fromKey(
          decoded['ayahSource'] as String?,
        ),
        ayahTapAction: CalligraphicAyahTapAction.fromKey(
          decoded['ayahTapAction'] as String?,
        ),
        cornerRadiusDp: ((decoded['cornerRadiusDp'] as num?)?.toInt() ?? 20)
            .clamp(8, 28),
      );
    } on Object {
      return const CalligraphicWidgetConfig();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalligraphicWidgetConfig &&
          other.presetId == presetId &&
          other.bgColorArgb == bgColorArgb &&
          other.opacity == opacity &&
          other.textColorArgb == textColorArgb &&
          other.accentColorArgb == accentColorArgb &&
          other.scale == scale &&
          other.paddingDp == paddingDp &&
          other.textShadowEnabled == textShadowEnabled &&
          other.ayahInterval == ayahInterval &&
          other.ayahSource == ayahSource &&
          other.ayahTapAction == ayahTapAction &&
          other.cornerRadiusDp == cornerRadiusDp;

  @override
  int get hashCode => Object.hash(
    presetId,
    bgColorArgb,
    opacity,
    textColorArgb,
    accentColorArgb,
    scale,
    paddingDp,
    textShadowEnabled,
    ayahInterval,
    ayahSource,
    ayahTapAction,
    cornerRadiusDp,
  );
}
