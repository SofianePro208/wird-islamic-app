import 'package:material_ui/material_ui.dart';

import '../../features/prayer_times/domain/prayer_entities.dart';

/// Centralized design system constants for Wird v3.1.0 (Material 3 polish).
abstract final class WirdDesignTokens {
  // Border radii
  static const double cardRadius = 16.0;
  static const double heroRadius = 24.0;
  static const double sheetRadius = 24.0;
  static const double pillRadius = 20.0;
  static const double miniPlayerRadius = 18.0;

  // Spacing scale
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 12.0;
  static const double spaceLg = 16.0;
  static const double spaceXl = 24.0;

  // Subtle geometric pattern opacity (strictly 3%..5% on hero headers only).
  static const double heroPatternOpacity = 0.04;

  // Floating Mini-Player clearance height so lists never clip beneath it.
  static const double floatingMiniPlayerClearance = 82.0;

  // Consistent tabular numeric feature for live timers, tasbih, and progress %.
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  // Navigation bar height (sleeker Material 3 proportions).
  static const double navBarHeight = 62.0;

  // Motion durations that automatically collapse when Reduce Motion is enabled.
  static Duration motionDuration(
    BuildContext context, {
    Duration normal = const Duration(milliseconds: 260),
  }) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return reduce ? Duration.zero : normal;
  }

  static bool shouldReduceMotion(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}

/// Time-of-day sky phase driving the live Dynamic Sky Prayer Header gradient.
enum PrayerSkyPeriod {
  fajr('سكون الفجر'),
  sunrise('إشراقة الصباح'),
  dhuhr('نور الظهيرة'),
  asr('دفء العصر'),
  maghrib('شفق المغرب'),
  isha('سكينة الليل');

  const PrayerSkyPeriod(this.labelAr);
  final String labelAr;
}

/// WCAG-AA verified gradient specification for a given sky period.
@immutable
final class DynamicSkyPalette {
  const DynamicSkyPalette({
    required this.period,
    required this.start,
    required this.end,
    required this.foreground,
    required this.accent,
  });

  final PrayerSkyPeriod period;
  final Color start;
  final Color end;
  final Color foreground;
  final Color accent;
}

/// Resolves serene sky gradients matching the actual prayer schedule period
/// with guaranteed readable WCAG AA foreground contrast in both modes.
abstract final class DynamicSkyHeader {
  static PrayerSkyPeriod resolvePeriod(
    DailyPrayerSchedule schedule,
    DateTime now,
  ) {
    final fajr = schedule.timeOf(PrayerType.fajr);
    final sunrise = schedule.timeOf(PrayerType.sunrise);
    final dhuhr = schedule.timeOf(PrayerType.dhuhr);
    final asr = schedule.timeOf(PrayerType.asr);
    final maghrib = schedule.timeOf(PrayerType.maghrib);
    final isha = schedule.timeOf(PrayerType.isha);

    if (!now.isBefore(isha) || now.isBefore(fajr)) {
      return PrayerSkyPeriod.isha;
    }
    if (!now.isBefore(maghrib)) {
      return PrayerSkyPeriod.maghrib;
    }
    if (!now.isBefore(asr)) {
      return PrayerSkyPeriod.asr;
    }
    if (!now.isBefore(dhuhr)) {
      return PrayerSkyPeriod.dhuhr;
    }
    if (!now.isBefore(sunrise)) {
      return PrayerSkyPeriod.sunrise;
    }
    return PrayerSkyPeriod.fajr;
  }

  /// Every gradient pairs deep saturated tones with pure white text (`>= 4.5:1`
  /// contrast on both [start] and [end]) so readability holds in Light & Dark.
  static DynamicSkyPalette paletteFor(
    PrayerSkyPeriod period, {
    required Brightness brightness,
  }) {
    final isDark = brightness == Brightness.dark;
    return switch (period) {
      PrayerSkyPeriod.fajr => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF10203A) : const Color(0xFF183153),
        end: isDark ? const Color(0xFF1E3A5F) : const Color(0xFF2B5175),
        foreground: Colors.white,
        accent: const Color(0xFFE7C986),
      ),
      PrayerSkyPeriod.sunrise => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF3E2F42) : const Color(0xFF563B59),
        end: isDark ? const Color(0xFF5C3A38) : const Color(0xFF7B4B3E),
        foreground: Colors.white,
        accent: const Color(0xFFF6D79A),
      ),
      PrayerSkyPeriod.dhuhr => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF0B3F36) : const Color(0xFF0B4E42),
        end: isDark ? const Color(0xFF125A4E) : const Color(0xFF16695B),
        foreground: Colors.white,
        accent: const Color(0xFFF0D493),
      ),
      PrayerSkyPeriod.asr => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF3F3019) : const Color(0xFF5C431C),
        end: isDark ? const Color(0xFF5B3F1F) : const Color(0xFF755223),
        foreground: Colors.white,
        accent: const Color(0xFFF5D89B),
      ),
      PrayerSkyPeriod.maghrib => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF2F1D3A) : const Color(0xFF47254E),
        end: isDark ? const Color(0xFF5D2A33) : const Color(0xFF7A353D),
        foreground: Colors.white,
        accent: const Color(0xFFF4CFA0),
      ),
      PrayerSkyPeriod.isha => DynamicSkyPalette(
        period: period,
        start: isDark ? const Color(0xFF0B1324) : const Color(0xFF111C33),
        end: isDark ? const Color(0xFF172742) : const Color(0xFF1E3254),
        foreground: Colors.white,
        accent: const Color(0xFFE4C982),
      ),
    };
  }
}
