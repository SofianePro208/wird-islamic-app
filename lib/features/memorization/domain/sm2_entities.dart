import 'package:flutter/foundation.dart';

/// Quality ratings for the simplified deterministic SM-2 spaced repetition algorithm.
enum MemorizationRating {
  again('نسيت', 1),
  hard('صعب', 3),
  good('جيد', 4),
  easy('ممتاز', 5);

  const MemorizationRating(this.labelAr, this.quality);
  final String labelAr;
  final int quality;

  static MemorizationRating? fromKey(String? key) {
    if (key == null) return null;
    for (final r in MemorizationRating.values) {
      if (r.name == key) return r;
    }
    return null;
  }
}

/// Persisted SM-2 state for a memorized Surah.
@immutable
final class SurahReviewItem {
  const SurahReviewItem({
    required this.surahId,
    required this.repetitions,
    required this.intervalDays,
    required this.easeFactor,
    required this.nextReviewDate,
    this.lastReviewedAt,
    this.lastRating,
  });

  factory SurahReviewItem.initial(int surahId, DateTime now) {
    final today = Sm2Scheduler.dateOnly(now);
    return SurahReviewItem(
      surahId: surahId,
      repetitions: 0,
      intervalDays: 0,
      easeFactor: Sm2Scheduler.defaultEaseFactor,
      nextReviewDate: today,
    );
  }

  factory SurahReviewItem.fromJson(Map<String, dynamic> json) {
    final surahId = (json['surahId'] as num?)?.toInt() ?? 1;
    final reps = ((json['repetitions'] as num?)?.toInt() ?? 0).clamp(0, 10000);
    final interval = ((json['intervalDays'] as num?)?.toInt() ?? 0).clamp(
      0,
      36500,
    );
    final ef = ((json['easeFactor'] as num?)?.toDouble() ?? 2.5).clamp(
      Sm2Scheduler.minEaseFactor,
      4.0,
    );
    final nextRaw = json['nextReviewDate'] as String?;
    final parsedNext = nextRaw != null ? DateTime.tryParse(nextRaw) : null;
    final lastRaw = json['lastReviewedAt'] as String?;
    final parsedLast = lastRaw != null ? DateTime.tryParse(lastRaw) : null;

    return SurahReviewItem(
      surahId: surahId.clamp(1, 114),
      repetitions: reps,
      intervalDays: interval,
      easeFactor: ef,
      nextReviewDate: Sm2Scheduler.dateOnly(parsedNext ?? DateTime.now()),
      lastReviewedAt: parsedLast,
      lastRating: MemorizationRating.fromKey(json['lastRating'] as String?),
    );
  }

  final int surahId;
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewDate;
  final DateTime? lastReviewedAt;
  final MemorizationRating? lastRating;

  bool isDueOn(DateTime now) {
    final today = Sm2Scheduler.dateOnly(now);
    return !nextReviewDate.isAfter(today);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'surahId': surahId,
    'repetitions': repetitions,
    'intervalDays': intervalDays,
    'easeFactor': double.parse(easeFactor.toStringAsFixed(4)),
    'nextReviewDate': nextReviewDate.toIso8601String(),
    if (lastReviewedAt != null)
      'lastReviewedAt': lastReviewedAt!.toUtc().toIso8601String(),
    if (lastRating != null) 'lastRating': lastRating!.name,
  };
}

/// Optional daily reminder settings for memorized Surah review.
@immutable
final class MemorizationReviewPrefs {
  const MemorizationReviewPrefs({
    this.dailyReminderEnabled = false,
    this.reminderHour = 7,
    this.reminderMinute = 0,
  });

  factory MemorizationReviewPrefs.fromJson(Map<String, dynamic> json) {
    return MemorizationReviewPrefs(
      dailyReminderEnabled: json['dailyReminderEnabled'] == true,
      reminderHour: ((json['reminderHour'] as num?)?.toInt() ?? 7).clamp(0, 23),
      reminderMinute: ((json['reminderMinute'] as num?)?.toInt() ?? 0).clamp(
        0,
        59,
      ),
    );
  }

  final bool dailyReminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  MemorizationReviewPrefs copyWith({
    bool? dailyReminderEnabled,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return MemorizationReviewPrefs(
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      reminderHour: (reminderHour ?? this.reminderHour).clamp(0, 23),
      reminderMinute: (reminderMinute ?? this.reminderMinute).clamp(0, 59),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'dailyReminderEnabled': dailyReminderEnabled,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
  };
}

/// Pure, deterministic simplified SM-2 spaced repetition scheduler.
abstract final class Sm2Scheduler {
  static const double defaultEaseFactor = 2.5;
  static const double minEaseFactor = 1.3;

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Calculates the updated [SurahReviewItem] after rating [item] with [rating].
  static SurahReviewItem review({
    required SurahReviewItem item,
    required MemorizationRating rating,
    required DateTime now,
  }) {
    final today = dateOnly(now);
    final prevReps = item.repetitions;
    final prevInterval = item.intervalDays;
    final prevEf = item.easeFactor < minEaseFactor
        ? minEaseFactor
        : item.easeFactor;

    final int nextReps;
    final int nextInterval;
    final double nextEf;

    switch (rating) {
      case MemorizationRating.again:
        nextReps = 0;
        nextInterval = 1;
        nextEf = (prevEf - 0.2).clamp(minEaseFactor, 4.0);
      case MemorizationRating.hard:
        nextReps = prevReps == 0 ? 1 : prevReps;
        nextInterval = prevReps == 0
            ? 1
            : (prevInterval * 1.2).round().clamp(1, 36500);
        nextEf = (prevEf - 0.15).clamp(minEaseFactor, 4.0);
      case MemorizationRating.good:
        nextReps = prevReps + 1;
        if (prevReps == 0) {
          nextInterval = 1;
        } else if (prevReps == 1) {
          nextInterval = 6;
        } else {
          nextInterval = (prevInterval * prevEf).round().clamp(1, 36500);
        }
        nextEf = prevEf.clamp(minEaseFactor, 4.0);
      case MemorizationRating.easy:
        nextReps = prevReps + 1;
        if (prevReps == 0) {
          nextInterval = 4;
        } else if (prevReps == 1) {
          nextInterval = 10;
        } else {
          nextInterval = (prevInterval * prevEf * 1.3).round().clamp(1, 36500);
        }
        nextEf = (prevEf + 0.15).clamp(minEaseFactor, 4.0);
    }

    return SurahReviewItem(
      surahId: item.surahId,
      repetitions: nextReps,
      intervalDays: nextInterval,
      easeFactor: double.parse(nextEf.toStringAsFixed(4)),
      nextReviewDate: today.add(Duration(days: nextInterval)),
      lastReviewedAt: now,
      lastRating: rating,
    );
  }

  /// Returns all items due on or before [now], sorted oldest due first then surahId.
  static List<SurahReviewItem> dueToday(
    Iterable<SurahReviewItem> items,
    DateTime now,
  ) {
    final today = dateOnly(now);
    final due = items
        .where((i) => !i.nextReviewDate.isAfter(today))
        .toList(growable: false);
    due.sort((a, b) {
      final dateCmp = a.nextReviewDate.compareTo(b.nextReviewDate);
      if (dateCmp != 0) return dateCmp;
      return a.surahId.compareTo(b.surahId);
    });
    return due;
  }
}
