import 'package:flutter/foundation.dart';

import 'worship_entities.dart';

/// Single day cell inside the Worship Consistency Heatmap (0–4 intensity).
@immutable
final class WorshipHeatmapDay {
  const WorshipHeatmapDay({
    required this.date,
    required this.dateKey,
    required this.intensity,
    required this.obligatoryCount,
    required this.quranWirdDone,
    required this.morningAdhkarDone,
    required this.eveningAdhkarDone,
  });

  final DateTime date;
  final String dateKey;

  /// Discrete intensity bucket in `0..4`.
  final int intensity;
  final int obligatoryCount;
  final bool quranWirdDone;
  final bool morningAdhkarDone;
  final bool eveningAdhkarDone;

  bool get isActive => intensity > 0;
}

/// Calm statistical summary accompanying the heatmap (no pressure or sharing).
@immutable
final class WorshipHeatmapSummary {
  const WorshipHeatmapSummary({
    required this.longestStreakDays,
    required this.activeDaysThisMonth,
    required this.totalActiveDaysInYear,
  });

  final int longestStreakDays;
  final int activeDaysThisMonth;
  final int totalActiveDaysInYear;
}

/// Pure calculations for the 5-level (`0..4`) Worship Consistency Heatmap
/// covering obligatory prayers, Quran Wird, and daily morning/evening Adhkar.
abstract final class WorshipHeatmapCalculator {
  static const int maxIntensity = 4;

  /// Maps launcher shortcut URI (`wird://open/...`) strictly to known app routes.
  static String? resolveShortcutRoute(String uriString) {
    final uri = Uri.tryParse(uriString);
    if (uri == null || uri.scheme != 'wird' || uri.host != 'open') {
      return null;
    }
    return switch (uri.path) {
      '/quran' => '/quran',
      '/adhkar' => '/adhkar',
      '/qibla' => '/qibla',
      '/tasbih' => '/tasbih',
      '/prayer-times' => '/prayer-times',
      _ => null,
    };
  }

  /// Counts obligatory prayers completed on time or in congregation (`0..5`).
  static int obligatoryCompletedCount(DailyWorshipLog? log) {
    if (log == null) return 0;
    var count = 0;
    if (log.fajr.isCompletedOnTime) count++;
    if (log.dhuhr.isCompletedOnTime) count++;
    if (log.asr.isCompletedOnTime) count++;
    if (log.maghrib.isCompletedOnTime) count++;
    if (log.isha.isCompletedOnTime) count++;
    return count;
  }

  /// Discrete 0..4 intensity combining the 5 obligatory prayers (max 5 pts),
  /// Quran Wird (1 pt), morning Adhkar (1 pt), and evening Adhkar (1 pt) = 8 pts.
  static int intensityFor(DailyWorshipLog? log) {
    if (log == null) return 0;
    final prayers = obligatoryCompletedCount(log);
    final score =
        prayers +
        (log.quranWird ? 1 : 0) +
        (log.morningAdhkar ? 1 : 0) +
        (log.eveningAdhkar ? 1 : 0);
    if (score == 0) return 0;
    if (score <= 2) return 1;
    if (score <= 4) return 2;
    if (score <= 6) return 3;
    return 4;
  }

  static WorshipHeatmapDay _buildDay(
    DateTime date,
    Map<String, DailyWorshipLog> logs,
  ) {
    final normalized = WorshipCalculator.dateOnly(date);
    final key = WorshipCalculator.dateKey(normalized);
    final log = logs[key];
    return WorshipHeatmapDay(
      date: normalized,
      dateKey: key,
      intensity: intensityFor(log),
      obligatoryCount: obligatoryCompletedCount(log),
      quranWirdDone: log?.quranWird ?? false,
      morningAdhkarDone: log?.morningAdhkar ?? false,
      eveningAdhkarDone: log?.eveningAdhkar ?? false,
    );
  }

  static List<WorshipHeatmapDay> buildMonthlyDays(
    Map<String, DailyWorshipLog> logs, {
    required int year,
    required int month,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return List<WorshipHeatmapDay>.generate(
      daysInMonth,
      (i) => _buildDay(DateTime(year, month, i + 1), logs),
      growable: false,
    );
  }

  /// Returns all 365/366 calendar days of [year] in chronological order.
  static List<WorshipHeatmapDay> buildYearlyDays(
    Map<String, DailyWorshipLog> logs, {
    required int year,
  }) {
    final start = DateTime(year);
    final end = DateTime(year + 1);
    final days = end.difference(start).inDays;
    return List<WorshipHeatmapDay>.generate(
      days,
      (i) => _buildDay(DateTime(year, 1, 1 + i), logs),
      growable: false,
    );
  }

  /// Returns the longest consecutive streak of active days (`intensity > 0`)
  /// up to and including [today], ignoring future dates.
  static int longestStreak(
    Map<String, DailyWorshipLog> logs, {
    required DateTime today,
  }) {
    final todayOnly = WorshipCalculator.dateOnly(today);
    final activeKeys = <DateTime>[];
    for (final entry in logs.entries) {
      if (intensityFor(entry.value) <= 0) continue;
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      final day = WorshipCalculator.dateOnly(parsed);
      if (day.isAfter(todayOnly)) continue;
      activeKeys.add(day);
    }
    if (activeKeys.isEmpty) return 0;
    activeKeys.sort();

    var best = 1;
    var current = 1;
    for (var i = 1; i < activeKeys.length; i++) {
      final diff = activeKeys[i].difference(activeKeys[i - 1]).inDays;
      if (diff == 0) {
        continue;
      } else if (diff == 1) {
        current++;
        if (current > best) best = current;
      } else {
        current = 1;
      }
    }
    return best;
  }

  static WorshipHeatmapSummary computeSummary(
    Map<String, DailyWorshipLog> logs, {
    required DateTime referenceDate,
  }) {
    final monthDays = buildMonthlyDays(
      logs,
      year: referenceDate.year,
      month: referenceDate.month,
    );
    final yearDays = buildYearlyDays(logs, year: referenceDate.year);

    return WorshipHeatmapSummary(
      longestStreakDays: longestStreak(logs, today: referenceDate),
      activeDaysThisMonth: monthDays.where((d) => d.isActive).length,
      totalActiveDaysInYear: yearDays.where((d) => d.isActive).length,
    );
  }
}
