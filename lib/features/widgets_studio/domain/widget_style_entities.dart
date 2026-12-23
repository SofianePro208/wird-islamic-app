import 'dart:convert';

import 'package:flutter/foundation.dart';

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
    this.presetId = 'emerald_light',
    this.useSystemDefault = true,
    this.bgColorArgb = 0xFFFAF8F4,
    this.opacity = 0.96,
    this.textColorArgb = 0xFF16231F,
    this.accentColorArgb = 0xFF0F5C4A,
    this.cornerRadiusDp = 20,
  });

  /// Preset key for quick identification and UI highlighting.
  final String presetId;

  /// When `true` and user hasn't picked a custom look, Android uses day/night defaults.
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
  }) {
    return WidgetStyleConfig(
      presetId: presetId ?? this.presetId,
      useSystemDefault: useSystemDefault ?? this.useSystemDefault,
      bgColorArgb: (bgColorArgb ?? this.bgColorArgb) | 0xFF000000,
      opacity: (opacity ?? this.opacity).clamp(0.0, 1.0),
      textColorArgb: (textColorArgb ?? this.textColorArgb) | 0xFF000000,
      accentColorArgb: (accentColorArgb ?? this.accentColorArgb) | 0xFF000000,
      cornerRadiusDp: (cornerRadiusDp ?? this.cornerRadiusDp).clamp(8, 28),
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'presetId': presetId,
    'useSystemDefault': useSystemDefault,
    'bgColorArgb': bgColorArgb | 0xFF000000,
    'opacity': opacity.clamp(0.0, 1.0),
    'textColorArgb': textColorArgb | 0xFF000000,
    'accentColorArgb': accentColorArgb | 0xFF000000,
    'cornerRadiusDp': cornerRadiusDp.clamp(8, 28),
    'effectiveBgColorArgb': effectiveBgColorArgb(),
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
        presetId: (decoded['presetId'] as String?) ?? 'custom',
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
      );
    } on Object {
      return const WidgetStyleConfig();
    }
  }

  /// Curated presets covering light, dark, AMOLED, transparent glass, and classic themes.
  static const List<WidgetStylePreset> presets = <WidgetStylePreset>[
    WidgetStylePreset(
      id: 'emerald_light',
      labelAr: 'زمردي نهاري',
      config: WidgetStyleConfig(useSystemDefault: false),
    ),
    WidgetStylePreset(
      id: 'emerald_dark',
      labelAr: 'زمردي ليلي',
      config: WidgetStyleConfig(
        presetId: 'emerald_dark',
        useSystemDefault: false,
        bgColorArgb: 0xFF101E1A,
        textColorArgb: 0xFFEFF5F2,
        accentColorArgb: 0xFF6CD1B2,
      ),
    ),
    WidgetStylePreset(
      id: 'amoled_gold',
      labelAr: 'AMOLED ذهبي',
      config: WidgetStyleConfig(
        presetId: 'amoled_gold',
        useSystemDefault: false,
        bgColorArgb: 0xFF000000,
        opacity: 1.0,
        textColorArgb: 0xFFF5EEDB,
        accentColorArgb: 0xFFE3BE62,
      ),
    ),
    WidgetStylePreset(
      id: 'transparent_glass',
      labelAr: 'شفاف زجاجي',
      config: WidgetStyleConfig(
        presetId: 'transparent_glass',
        useSystemDefault: false,
        bgColorArgb: 0xFF0E2B24,
        opacity: 0.35,
        textColorArgb: 0xFFFFFFFF,
        accentColorArgb: 0xFFE3BE62,
      ),
    ),
    WidgetStylePreset(
      id: 'fully_transparent',
      labelAr: 'شفاف تماماً',
      config: WidgetStyleConfig(
        presetId: 'fully_transparent',
        useSystemDefault: false,
        bgColorArgb: 0xFF000000,
        opacity: 0.0,
        textColorArgb: 0xFFFFFFFF,
        accentColorArgb: 0xFFF2D27C,
      ),
    ),
    WidgetStylePreset(
      id: 'warm_ivory',
      labelAr: 'عاجي دافئ',
      config: WidgetStyleConfig(
        presetId: 'warm_ivory',
        useSystemDefault: false,
        bgColorArgb: 0xFFF6EFE2,
        opacity: 0.98,
        textColorArgb: 0xFF2C2217,
        accentColorArgb: 0xFF6E4B2B,
      ),
    ),
    WidgetStylePreset(
      id: 'andalusian_blue',
      labelAr: 'أزرق أندلسي',
      config: WidgetStyleConfig(
        presetId: 'andalusian_blue',
        useSystemDefault: false,
        bgColorArgb: 0xFF0E2940,
        opacity: 0.94,
        textColorArgb: 0xFFEDF5FB,
        accentColorArgb: 0xFF7CC4F2,
      ),
    ),
    WidgetStylePreset(
      id: 'burgundy_royal',
      labelAr: 'عقيقي ملكي',
      config: WidgetStyleConfig(
        presetId: 'burgundy_royal',
        useSystemDefault: false,
        bgColorArgb: 0xFF3E121E,
        opacity: 0.94,
        textColorArgb: 0xFFFAF0F2,
        accentColorArgb: 0xFFE6BE74,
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
          other.cornerRadiusDp == cornerRadiusDp;

  @override
  int get hashCode => Object.hash(
    presetId,
    useSystemDefault,
    bgColorArgb,
    opacity,
    textColorArgb,
    accentColorArgb,
    cornerRadiusDp,
  );
}
