import 'package:flutter/foundation.dart';

import 'quran_entities.dart';

/// Whether a Khatmah plan was configured by total duration or daily pace.
enum KhatmahPlanMode {
  byDays('حسب عدد الأيام'),
  byDailyPages('حسب الورد اليومي');

  const KhatmahPlanMode(this.labelAr);
  final String labelAr;

  static KhatmahPlanMode fromName(String? name) {
    return KhatmahPlanMode.values.firstWhere(
      (value) => value.name == name,
      orElse: () => KhatmahPlanMode.byDays,
    );
  }
}

/// Pace status relative to the active schedule anchor date.
enum KhatmahPaceStatus { completed, ahead, onTrack, behind }

/// Inclusive page range for a single day's Khatmah reading portion (`1..604`).
@immutable
final class KhatmahDailyRange {
  const KhatmahDailyRange({required this.startPage, required this.endPage});

  final int startPage;
  final int endPage;

  int get pageCount => (endPage - startPage + 1).clamp(0, 604);
}

/// Human-readable Surah/Ayah boundary labels resolved from SQLite for a range.
@immutable
final class KhatmahRangeBounds {
  const KhatmahRangeBounds({
    required this.startPage,
    required this.startSurahNameAr,
    required this.startAyahNumber,
    required this.endPage,
    required this.endSurahNameAr,
    required this.endAyahNumber,
  });

  final int startPage;
  final String startSurahNameAr;
  final int startAyahNumber;
  final int endPage;
  final String endSurahNameAr;
  final int endAyahNumber;
}

/// Persisted Khatmah plan stored locally on-device.
@immutable
final class KhatmahPlan {
  const KhatmahPlan({
    required this.startDate,
    required this.totalDays,
    required this.completedPages,
    required this.anchorDate,
    required this.anchorCompletedPages,
    this.mode = KhatmahPlanMode.byDays,
    this.targetPagesPerDay = 21,
    this.reminderEnabled = false,
    this.reminderHour = 21,
    this.reminderMinute = 0,
    this.completedAt,
  });

  final DateTime startDate;
  final int totalDays;
  final int completedPages;
  final DateTime anchorDate;
  final int anchorCompletedPages;
  final KhatmahPlanMode mode;
  final int targetPagesPerDay;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final DateTime? completedAt;

  bool get isCompleted => completedPages >= QuranConstants.totalPages;

  KhatmahPlan copyWith({
    DateTime? startDate,
    int? totalDays,
    int? completedPages,
    DateTime? anchorDate,
    int? anchorCompletedPages,
    KhatmahPlanMode? mode,
    int? targetPagesPerDay,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    final safeCompleted = (completedPages ?? this.completedPages).clamp(
      0,
      QuranConstants.totalPages,
    );
    final safeAnchorCompleted =
        (anchorCompletedPages ?? this.anchorCompletedPages).clamp(
          0,
          safeCompleted,
        );
    return KhatmahPlan(
      startDate: startDate ?? this.startDate,
      totalDays: (totalDays ?? this.totalDays).clamp(1, 365),
      completedPages: safeCompleted,
      anchorDate: anchorDate ?? this.anchorDate,
      anchorCompletedPages: safeAnchorCompleted,
      mode: mode ?? this.mode,
      targetPagesPerDay: (targetPagesPerDay ?? this.targetPagesPerDay).clamp(
        1,
        QuranConstants.totalPages,
      ),
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: (reminderHour ?? this.reminderHour).clamp(0, 23),
      reminderMinute: (reminderMinute ?? this.reminderMinute).clamp(0, 59),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'startDate': _fmtDate(startDate),
    'totalDays': totalDays,
    'completedPages': completedPages,
    'anchorDate': _fmtDate(anchorDate),
    'anchorCompletedPages': anchorCompletedPages,
    'mode': mode.name,
    'targetPagesPerDay': targetPagesPerDay,
    'reminderEnabled': reminderEnabled,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
    'completedAt': completedAt?.toUtc().toIso8601String(),
  };

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return null;
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static KhatmahPlan? fromJson(Map<String, dynamic> json) {
    final start = _parseDate(json['startDate'] as String?);
    if (start == null) {
      return null;
    }
    final anchor = _parseDate(json['anchorDate'] as String?) ?? start;
    final completed = ((json['completedPages'] as num?)?.toInt() ?? 0).clamp(
      0,
      QuranConstants.totalPages,
    );
    final anchorCompleted =
        ((json['anchorCompletedPages'] as num?)?.toInt() ?? 0).clamp(
          0,
          completed,
        );
    final completedAtRaw = json['completedAt'] as String?;

    return KhatmahPlan(
      startDate: start,
      totalDays: ((json['totalDays'] as num?)?.toInt() ?? 30).clamp(1, 365),
      completedPages: completed,
      anchorDate: anchor,
      anchorCompletedPages: anchorCompleted,
      mode: KhatmahPlanMode.fromName(json['mode'] as String?),
      targetPagesPerDay: ((json['targetPagesPerDay'] as num?)?.toInt() ?? 21)
          .clamp(1, QuranConstants.totalPages),
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
      reminderHour: ((json['reminderHour'] as num?)?.toInt() ?? 21).clamp(
        0,
        23,
      ),
      reminderMinute: ((json['reminderMinute'] as num?)?.toInt() ?? 0).clamp(
        0,
        59,
      ),
      completedAt: completedAtRaw != null
          ? DateTime.tryParse(completedAtRaw)
          : null,
    );
  }
}

/// Evaluated live summary of a [KhatmahPlan] relative to a reference date.
@immutable
final class KhatmahProgressSnapshot {
  const KhatmahProgressSnapshot({
    required this.completedPages,
    required this.remainingPages,
    required this.progressFraction,
    required this.elapsedDays,
    required this.remainingDays,
    required this.expectedPagesByToday,
    required this.paceDeltaPages,
    required this.paceStatus,
    required this.todayRange,
    required this.recommendedDailyPages,
    required this.estimatedEndDate,
  });

  final int completedPages;
  final int remainingPages;
  final double progressFraction;
  final int elapsedDays;
  final int remainingDays;
  final int expectedPagesByToday;
  final int paceDeltaPages;
  final KhatmahPaceStatus paceStatus;
  final KhatmahDailyRange? todayRange;
  final int recommendedDailyPages;
  final DateTime estimatedEndDate;
}

/// Pure, deterministic 604-page division and Smart Catch-up calculator.
abstract final class KhatmahCalculator {
  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Creates a new plan evenly dividing all 604 pages over [totalDays].
  static KhatmahPlan createByDays({
    required int totalDays,
    required DateTime startDate,
    bool reminderEnabled = false,
    int reminderHour = 21,
    int reminderMinute = 0,
  }) {
    final safeDays = totalDays.clamp(1, 365);
    final safeStart = _dayOnly(startDate);
    final daily = (QuranConstants.totalPages / safeDays).ceil();
    return KhatmahPlan(
      startDate: safeStart,
      totalDays: safeDays,
      completedPages: 0,
      anchorDate: safeStart,
      anchorCompletedPages: 0,
      targetPagesPerDay: daily,
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour.clamp(0, 23),
      reminderMinute: reminderMinute.clamp(0, 59),
    );
  }

  /// Creates a new plan reading [pagesPerDay] pages daily until page 604.
  static KhatmahPlan createByDailyPages({
    required int pagesPerDay,
    required DateTime startDate,
    bool reminderEnabled = false,
    int reminderHour = 21,
    int reminderMinute = 0,
  }) {
    final safePages = pagesPerDay.clamp(1, QuranConstants.totalPages);
    final safeDays = (QuranConstants.totalPages / safePages).ceil().clamp(
      1,
      365,
    );
    final safeStart = _dayOnly(startDate);
    return KhatmahPlan(
      startDate: safeStart,
      totalDays: safeDays,
      completedPages: 0,
      anchorDate: safeStart,
      anchorCompletedPages: 0,
      mode: KhatmahPlanMode.byDailyPages,
      targetPagesPerDay: safePages,
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour.clamp(0, 23),
      reminderMinute: reminderMinute.clamp(0, 59),
    );
  }

  /// Splits [remainingPages] starting at [startPage] evenly across
  /// [remainingDays] with zero gaps, zero overlaps, and exact `1..604` bounds.
  static List<KhatmahDailyRange> buildRemainingRanges({
    required int startPage,
    required int remainingPages,
    required int remainingDays,
  }) {
    if (remainingPages <= 0 || startPage > QuranConstants.totalPages) {
      return const <KhatmahDailyRange>[];
    }
    final clampedStart = startPage.clamp(1, QuranConstants.totalPages);
    final maxPossiblePages = QuranConstants.totalPages - clampedStart + 1;
    final total = remainingPages.clamp(1, maxPossiblePages);
    final days = remainingDays.clamp(1, total);

    final base = total ~/ days;
    final extra = total % days;
    final ranges = <KhatmahDailyRange>[];
    var cursor = clampedStart;

    for (var i = 0; i < days && cursor <= QuranConstants.totalPages; i++) {
      final count = base + (i < extra ? 1 : 0);
      final end = (cursor + count - 1).clamp(cursor, QuranConstants.totalPages);
      ranges.add(KhatmahDailyRange(startPage: cursor, endPage: end));
      cursor = end + 1;
    }
    return ranges;
  }

  /// Evaluates live progress, today's assigned reading range, and pace status.
  static KhatmahProgressSnapshot evaluate(KhatmahPlan plan, DateTime today) {
    final safeToday = _dayOnly(today);
    final start = _dayOnly(plan.startDate);
    final anchor = _dayOnly(plan.anchorDate);
    final completed = plan.completedPages.clamp(0, QuranConstants.totalPages);
    final remaining = QuranConstants.totalPages - completed;
    final fraction = (completed / QuranConstants.totalPages).clamp(0.0, 1.0);
    final endDate = DateTime(
      start.year,
      start.month,
      start.day + plan.totalDays - 1,
    );

    if (remaining == 0) {
      final elapsedAll = (safeToday.difference(start).inDays + 1).clamp(
        1,
        plan.totalDays,
      );
      return KhatmahProgressSnapshot(
        completedPages: QuranConstants.totalPages,
        remainingPages: 0,
        progressFraction: 1.0,
        elapsedDays: elapsedAll,
        remainingDays: 0,
        expectedPagesByToday: QuranConstants.totalPages,
        paceDeltaPages: 0,
        paceStatus: KhatmahPaceStatus.completed,
        todayRange: null,
        recommendedDailyPages: 0,
        estimatedEndDate: endDate,
      );
    }

    final totalElapsed = (safeToday.difference(start).inDays + 1).clamp(1, 365);
    final daysLeftFromToday = (endDate.difference(safeToday).inDays + 1).clamp(
      1,
      365,
    );

    final anchorElapsedDays = (safeToday.difference(anchor).inDays + 1).clamp(
      1,
      365,
    );
    final anchorTotalDays = (endDate.difference(anchor).inDays + 1).clamp(
      1,
      365,
    );
    final anchorPages = (QuranConstants.totalPages - plan.anchorCompletedPages)
        .clamp(0, QuranConstants.totalPages);
    final anchorRanges = buildRemainingRanges(
      startPage: plan.anchorCompletedPages + 1,
      remainingPages: anchorPages,
      remainingDays: anchorTotalDays,
    );

    var expectedByYesterday = plan.anchorCompletedPages;
    var expectedByToday = plan.anchorCompletedPages;
    for (var i = 0; i < anchorRanges.length; i++) {
      if (i < anchorElapsedDays - 1) {
        expectedByYesterday = anchorRanges[i].endPage;
      }
      if (i < anchorElapsedDays) {
        expectedByToday = anchorRanges[i].endPage;
      }
    }
    if (anchorElapsedDays > anchorRanges.length && anchorRanges.isNotEmpty) {
      expectedByYesterday = QuranConstants.totalPages;
      expectedByToday = QuranConstants.totalPages;
    }

    final paceDelta = completed - expectedByYesterday;
    final paceStatus = completed >= expectedByToday
        ? (completed > expectedByToday
              ? KhatmahPaceStatus.ahead
              : KhatmahPaceStatus.onTrack)
        : (paceDelta < 0
              ? KhatmahPaceStatus.behind
              : KhatmahPaceStatus.onTrack);

    // Today's range starts right after completedPages, sized by the current
    // remaining-plan quota so reading seamlessly resumes where the user stopped.
    final liveRanges = buildRemainingRanges(
      startPage: completed + 1,
      remainingPages: remaining,
      remainingDays: daysLeftFromToday,
    );
    final todayRange = liveRanges.isNotEmpty ? liveRanges.first : null;
    final recommendedDaily = (remaining / daysLeftFromToday).ceil();

    return KhatmahProgressSnapshot(
      completedPages: completed,
      remainingPages: remaining,
      progressFraction: fraction,
      elapsedDays: totalElapsed,
      remainingDays: daysLeftFromToday,
      expectedPagesByToday: expectedByToday,
      paceDeltaPages: paceDelta,
      paceStatus: paceStatus,
      todayRange: todayRange,
      recommendedDailyPages: recommendedDaily,
      estimatedEndDate: endDate,
    );
  }

  /// Redistributes remaining pages cleanly across remaining days (or
  /// [newRemainingDays] if supplied) without losing any completed pages.
  static KhatmahPlan smartCatchUp(
    KhatmahPlan plan,
    DateTime today, {
    int? newRemainingDays,
  }) {
    final safeToday = _dayOnly(today);
    final start = _dayOnly(plan.startDate);
    final completed = plan.completedPages.clamp(0, QuranConstants.totalPages);
    final remaining = QuranConstants.totalPages - completed;
    if (remaining <= 0) {
      return plan;
    }

    final originalEnd = DateTime(
      start.year,
      start.month,
      start.day + plan.totalDays - 1,
    );
    final defaultRemainingDays = (originalEnd.difference(safeToday).inDays + 1)
        .clamp(1, 365);
    final effectiveRemaining = (newRemainingDays ?? defaultRemainingDays).clamp(
      1,
      remaining,
    );
    final elapsedBeforeToday = safeToday.difference(start).inDays.clamp(0, 364);
    final updatedTotalDays = (elapsedBeforeToday + effectiveRemaining).clamp(
      1,
      365,
    );
    final updatedDaily = (remaining / effectiveRemaining).ceil();

    return plan.copyWith(
      totalDays: updatedTotalDays,
      anchorDate: safeToday,
      anchorCompletedPages: completed,
      targetPagesPerDay: updatedDaily,
      clearCompletedAt: true,
    );
  }
}
