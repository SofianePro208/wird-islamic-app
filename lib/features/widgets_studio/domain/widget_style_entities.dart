import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Font size presets applied cleanly across all 6 Android home-screen widgets.
enum WidgetFontSize {
  small('صغير', 0.88),
  medium('متوسط', 1.0),
  large('كبير', 1.15);

  const WidgetFontSize(this.labelAr, this.scale);
  final String labelAr;
  final double scale;

  static WidgetFontSize fromKey(String? key) {
    return WidgetFontSize.values.firstWhere(
      (value) => value.name == key,
      orElse: () => WidgetFontSize.medium,
    );
  }
}

/// Preset styling template offered in the Widget Customization Studio.
@immutable
final class WidgetStylePreset {
  const WidgetStylePreset({
    required this.id,
    required this.labelAr,
    required this.config,
  });

  final String id;
  final String labelAr;
  final WidgetStyleConfig config;
}

/// Persisted customization settings applied to all 6 Android home screen widgets.
///
/// Android renders backgrounds using an anti-aliased rounded-rect `Bitmap`
/// (`Canvas.drawRoundRect`) so rounded corners remain crisp at every opacity
/// from `0%` (fully transparent) to `100%` (fully opaque).
@immutable
final class WidgetStyleConfig {
  const WidgetStyleConfig({
    this.presetId = 'auto',
    this.useSystemDefault = true,
    this.bgColorArgb = 0xFFFAF8F4,
    this.opacity = 0.96,
    this.textColorArgb = 0xFF16231F,
    this.accentColorArgb = 0xFF0F5C4A,
    this.cornerRadiusDp = 20,
    this.fontSize = WidgetFontSize.medium,
    this.showHijriDate = true,
    this.showCityName = true,
    this.showCountdown = true,
    this.showDailyDhikr = true,
  });

  /// Preset key for quick identification and UI highlighting.
  final String presetId;

  /// When `true`, Android follows the device day/night palette automatically.
  final bool useSystemDefault;

  /// Base RGB background color (alpha ignored in favor of [opacity]).
  final int bgColorArgb;

  /// Background opacity clamped to `[0.0, 1.0]` (`0%..100%`).
  final double opacity;

  /// Primary text color ARGB.
  final int textColorArgb;

  /// Highlight/accent color ARGB (countdown, progress bar, headers, buttons).
  final int accentColorArgb;

  /// Rounded corner radius in density-independent pixels (`8..28`).
  final int cornerRadiusDp;

  /// Relative typography scale applied across all 6 widgets.
  final WidgetFontSize fontSize;

  /// Optional widget element visibility toggles.
  final bool showHijriDate;
  final bool showCityName;
  final bool showCountdown;
  final bool showDailyDhikr;

  /// Computes the final 32-bit ARGB color after applying [opacity] to [bgColorArgb].
  int effectiveBgColorArgb() {
    final safeOpacity = opacity.clamp(0.0, 1.0);
    final alpha = (safeOpacity * 255).round().clamp(0, 255);
    return (alpha << 24) | (bgColorArgb & 0x00FFFFFF);
  }

  /// Derives a readable muted secondary text color blended from text & background.
  int secondaryTextColorArgb() {
    return (0xCC << 24) | (textColorArgb & 0x00FFFFFF);
  }

  /// Returns opacity percentage as integer `0..100`.
  int get opacityPercent => (opacity.clamp(0.0, 1.0) * 100).round();

  WidgetStyleConfig copyWith({
    String? presetId,
    bool? useSystemDefault,
    int? bgColorArgb,
    double? opacity,
    int? textColorArgb,
    int? accentColorArgb,
    int? cornerRadiusDp,
    WidgetFontSize? fontSize,
    bool? showHijriDate,
    bool? showCityName,
    bool? showCountdown,
    bool? showDailyDhikr,
  }) {
    return WidgetStyleConfig(
      presetId: presetId ?? this.presetId,
      useSystemDefault: useSystemDefault ?? this.useSystemDefault,
      bgColorArgb: (bgColorArgb ?? this.bgColorArgb) | 0xFF000000,
      opacity: (opacity ?? this.opacity).clamp(0.0, 1.0),
      textColorArgb: (textColorArgb ?? this.textColorArgb) | 0xFF000000,
      accentColorArgb: (accentColorArgb ?? this.accentColorArgb) | 0xFF000000,
      cornerRadiusDp: (cornerRadiusDp ?? this.cornerRadiusDp).clamp(8, 28),
      fontSize: fontSize ?? this.fontSize,
      showHijriDate: showHijriDate ?? this.showHijriDate,
      showCityName: showCityName ?? this.showCityName,
      showCountdown: showCountdown ?? this.showCountdown,
      showDailyDhikr: showDailyDhikr ?? this.showDailyDhikr,
    );
  }

  Map<String, Object> toJson({bool? useArabicDigits}) => <String, Object>{
    'presetId': presetId,
    'useSystemDefault': useSystemDefault,
    'bgColorArgb': bgColorArgb | 0xFF000000,
    'opacity': opacity.clamp(0.0, 1.0),
    'textColorArgb': textColorArgb | 0xFF000000,
    'accentColorArgb': accentColorArgb | 0xFF000000,
    'cornerRadiusDp': cornerRadiusDp.clamp(8, 28),
    'effectiveBgColorArgb': effectiveBgColorArgb(),
    'fontSize': fontSize.name,
    'fontScale': fontSize.scale,
    'showHijriDate': showHijriDate,
    'showCityName': showCityName,
    'showCountdown': showCountdown,
    'showDailyDhikr': showDailyDhikr,
    'useArabicDigits': ?useArabicDigits,
  };

  String toEncodedJson() => jsonEncode(toJson());

  static WidgetStyleConfig fromEncodedJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const WidgetStyleConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const WidgetStyleConfig();
      }
      return WidgetStyleConfig(
        presetId: (decoded['presetId'] as String?) ?? 'auto',
        useSystemDefault: decoded['useSystemDefault'] is bool
            ? decoded['useSystemDefault'] as bool
            : false,
        bgColorArgb:
            ((decoded['bgColorArgb'] as num?)?.toInt() ?? 0xFFFAF8F4) |
            0xFF000000,
        opacity: ((decoded['opacity'] as num?)?.toDouble() ?? 0.96).clamp(
          0.0,
          1.0,
        ),
        textColorArgb:
            ((decoded['textColorArgb'] as num?)?.toInt() ?? 0xFF16231F) |
            0xFF000000,
        accentColorArgb:
            ((decoded['accentColorArgb'] as num?)?.toInt() ?? 0xFF0F5C4A) |
            0xFF000000,
        cornerRadiusDp: ((decoded['cornerRadiusDp'] as num?)?.toInt() ?? 20)
            .clamp(8, 28),
        fontSize: WidgetFontSize.fromKey(decoded['fontSize'] as String?),
        showHijriDate: decoded['showHijriDate'] is bool
            ? decoded['showHijriDate'] as bool
            : true,
        showCityName: decoded['showCityName'] is bool
            ? decoded['showCityName'] as bool
            : true,
        showCountdown: decoded['showCountdown'] is bool
            ? decoded['showCountdown'] as bool
            : true,
        showDailyDhikr: decoded['showDailyDhikr'] is bool
            ? decoded['showDailyDhikr'] as bool
            : true,
      );
    } on Object {
      return const WidgetStyleConfig();
    }
  }

  /// Seven requested core background styles: Auto, Dark, Light, Transparent Glass,
  /// Emerald, Night Blue, and Warm Gold.
  static const List<WidgetStylePreset> presets = <WidgetStylePreset>[
    WidgetStylePreset(
      id: 'auto',
      labelAr: 'تلقائي',
      config: WidgetStyleConfig(),
    ),
    WidgetStylePreset(
      id: 'dark',
      labelAr: 'داكن',
      config: WidgetStyleConfig(
        presetId: 'dark',
        useSystemDefault: false,
        bgColorArgb: 0xFF101715,
        textColorArgb: 0xFFF1F5F3,
        accentColorArgb: 0xFF72D2B4,
      ),
    ),
    WidgetStylePreset(
      id: 'light',
      labelAr: 'فاتح',
      config: WidgetStyleConfig(
        presetId: 'light',
        useSystemDefault: false,
        bgColorArgb: 0xFFFFFFFF,
        opacity: 0.98,
        textColorArgb: 0xFF18221F,
      ),
    ),
    WidgetStylePreset(
      id: 'glass',
      labelAr: 'زجاجي شفاف',
      config: WidgetStyleConfig(
        presetId: 'glass',
        useSystemDefault: false,
        bgColorArgb: 0xFF0E252D,
        opacity: 0.38,
        textColorArgb: 0xFFFFFFFF,
        accentColorArgb: 0xFFE3BE62,
      ),
    ),
    WidgetStylePreset(
      id: 'emerald',
      labelAr: 'زمردي',
      config: WidgetStyleConfig(
        presetId: 'emerald',
        useSystemDefault: false,
        bgColorArgb: 0xFF0B4638,
        textColorArgb: 0xFFF7FBF9,
        accentColorArgb: 0xFFE6C873,
      ),
    ),
    WidgetStylePreset(
      id: 'night_blue',
      labelAr: 'أزرق ليلي',
      config: WidgetStyleConfig(
        presetId: 'night_blue',
        useSystemDefault: false,
        bgColorArgb: 0xFF0E243B,
        textColorArgb: 0xFFEDF5FB,
        accentColorArgb: 0xFF7CC4F2,
      ),
    ),
    WidgetStylePreset(
      id: 'warm_gold',
      labelAr: 'ذهبي دافئ',
      config: WidgetStyleConfig(
        presetId: 'warm_gold',
        useSystemDefault: false,
        bgColorArgb: 0xFFF5ECD8,
        opacity: 0.97,
        textColorArgb: 0xFF2B2114,
        accentColorArgb: 0xFF9C7220,
      ),
    ),
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WidgetStyleConfig &&
          other.presetId == presetId &&
          other.useSystemDefault == useSystemDefault &&
          other.bgColorArgb == bgColorArgb &&
          other.opacity == opacity &&
          other.textColorArgb == textColorArgb &&
          other.accentColorArgb == accentColorArgb &&
          other.cornerRadiusDp == cornerRadiusDp &&
          other.fontSize == fontSize &&
          other.showHijriDate == showHijriDate &&
          other.showCityName == showCityName &&
          other.showCountdown == showCountdown &&
          other.showDailyDhikr == showDailyDhikr;

  @override
  int get hashCode => Object.hash(
    presetId,
    useSystemDefault,
    bgColorArgb,
    opacity,
    textColorArgb,
    accentColorArgb,
    cornerRadiusDp,
    fontSize,
    showHijriDate,
    showCityName,
    showCountdown,
    showDailyDhikr,
  );
}
