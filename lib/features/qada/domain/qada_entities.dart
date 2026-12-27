import 'package:flutter/foundation.dart';

/// Prayers tracked for missed/Qada makeup counts.
enum MissedPrayerType {
  fajr('الفجر'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء'),
  witr('الوتر');

  const MissedPrayerType(this.labelAr);
  final String labelAr;
}

/// One grouped missed fasting record (e.g., illness, travel, excuse) by year.
@immutable
final class QadaFastEntry {
  const QadaFastEntry({
    required this.id,
    required this.totalDays,
    required this.completedDays,
    required this.reason,
    required this.hijriYear,
    this.note = '',
    required this.createdAt,
  });

  factory QadaFastEntry.fromJson(Map<String, dynamic> json) {
    final total = ((json['totalDays'] as num?)?.toInt() ?? 1).clamp(1, 3650);
    final completed = ((json['completedDays'] as num?)?.toInt() ?? 0).clamp(
      0,
      total,
    );
    final createdRaw = json['createdAt'] as String?;
    return QadaFastEntry(
      id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
      totalDays: total,
      completedDays: completed,
      reason: (json['reason'] as String?) ?? 'عذر شرعي',
      hijriYear: ((json['hijriYear'] as num?)?.toInt() ?? 1447).clamp(
        1300,
        1600,
      ),
      note: (json['note'] as String?) ?? '',
      createdAt:
          (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
          DateTime.now(),
    );
  }

  static const List<String> presetReasons = <String>[
    'مرض',
    'سفر',
    'عذر شرعي',
    'أخرى',
  ];

  final String id;
  final int totalDays;
  final int completedDays;
  final String reason;
  final int hijriYear;
  final String note;
  final DateTime createdAt;

  int get remainingDays => (totalDays - completedDays).clamp(0, totalDays);

  QadaFastEntry copyWith({int? totalDays, int? completedDays, String? note}) {
    final nextTotal = (totalDays ?? this.totalDays).clamp(1, 3650);
    final nextCompleted = (completedDays ?? this.completedDays).clamp(
      0,
      nextTotal,
    );
    return QadaFastEntry(
      id: id,
      totalDays: nextTotal,
      completedDays: nextCompleted,
      reason: reason,
      hijriYear: hijriYear,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'totalDays': totalDays,
    'completedDays': completedDays,
    'reason': reason,
    'hijriYear': hijriYear,
    'note': note,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };
}

/// Chronological log entry recording every completed Qada prayer or fast day.
@immutable
final class QadaHistoryEntry {
  const QadaHistoryEntry({
    required this.id,
    required this.labelAr,
    required this.timestamp,
    this.note = '',
  });

  factory QadaHistoryEntry.fromJson(Map<String, dynamic> json) {
    final tsRaw = json['timestamp'] as String?;
    return QadaHistoryEntry(
      id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
      labelAr: (json['labelAr'] as String?) ?? '',
      timestamp:
          (tsRaw != null ? DateTime.tryParse(tsRaw) : null) ?? DateTime.now(),
      note: (json['note'] as String?) ?? '',
    );
  }

  final String id;
  final String labelAr;
  final DateTime timestamp;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'labelAr': labelAr,
    'timestamp': timestamp.toUtc().toIso8601String(),
    'note': note,
  };
}

/// Aggregate state for missed fasts and prayers with non-negative invariants.
@immutable
final class QadaState {
  const QadaState({
    this.missedPrayers = const <MissedPrayerType, int>{},
    this.fastEntries = const <QadaFastEntry>[],
    this.history = const <QadaHistoryEntry>[],
    this.reminderEnabled = false,
    this.reminderHour = 19,
    this.reminderMinute = 0,
  });

  factory QadaState.fromJson(Map<String, dynamic> json) {
    final prayersMap = <MissedPrayerType, int>{};
    final rawPrayers = json['missedPrayers'];
    if (rawPrayers is Map) {
      for (final p in MissedPrayerType.values) {
        final v = (rawPrayers[p.name] as num?)?.toInt() ?? 0;
        prayersMap[p] = v < 0 ? 0 : v;
      }
    }
    final rawFasts = json['fastEntries'];
    final fasts = rawFasts is List
        ? rawFasts
              .whereType<Map<dynamic, dynamic>>()
              .map((m) => QadaFastEntry.fromJson(Map<String, dynamic>.from(m)))
              .toList(growable: false)
        : const <QadaFastEntry>[];
    final rawHist = json['history'];
    final hist = rawHist is List
        ? rawHist
              .whereType<Map<dynamic, dynamic>>()
              .map(
                (m) => QadaHistoryEntry.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList(growable: false)
        : const <QadaHistoryEntry>[];
    return QadaState(
      missedPrayers: prayersMap,
      fastEntries: fasts,
      history: hist,
      reminderEnabled: json['reminderEnabled'] == true,
      reminderHour: ((json['reminderHour'] as num?)?.toInt() ?? 19).clamp(
        0,
        23,
      ),
      reminderMinute: ((json['reminderMinute'] as num?)?.toInt() ?? 0).clamp(
        0,
        59,
      ),
    );
  }

  final Map<MissedPrayerType, int> missedPrayers;
  final List<QadaFastEntry> fastEntries;
  final List<QadaHistoryEntry> history;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  int countFor(MissedPrayerType type) =>
      (missedPrayers[type] ?? 0).clamp(0, 1000000);

  int get totalMissedPrayers =>
      MissedPrayerType.values.fold<int>(0, (sum, p) => sum + countFor(p));

  int get totalRemainingFastDays =>
      fastEntries.fold<int>(0, (sum, e) => sum + e.remainingDays);

  int get totalCompletedFastDays =>
      fastEntries.fold<int>(0, (sum, e) => sum + e.completedDays);

  QadaState adjustPrayer(
    MissedPrayerType type,
    int delta, {
    DateTime? now,
    bool recordCompletion = false,
  }) {
    final prev = countFor(type);
    final nextVal = (prev + delta).clamp(0, 1000000);
    final nextMap = Map<MissedPrayerType, int>.from(missedPrayers)
      ..[type] = nextVal;
    final nextHistory = List<QadaHistoryEntry>.from(history);
    if (recordCompletion && nextVal < prev) {
      final ts = now ?? DateTime.now();
      nextHistory.insert(
        0,
        QadaHistoryEntry(
          id: 'qh_${ts.microsecondsSinceEpoch}',
          labelAr: 'قضاء صلاة ${type.labelAr}',
          timestamp: ts,
        ),
      );
    }
    return copyWith(
      missedPrayers: nextMap,
      history: nextHistory.take(100).toList(growable: false),
    );
  }

  QadaState adjustFastCompleted(String entryId, int delta, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    final nextFasts = <QadaFastEntry>[];
    final nextHistory = List<QadaHistoryEntry>.from(history);
    for (final e in fastEntries) {
      if (e.id == entryId) {
        final nextDone = (e.completedDays + delta).clamp(0, e.totalDays);
        if (nextDone > e.completedDays) {
          nextHistory.insert(
            0,
            QadaHistoryEntry(
              id: 'qf_${ts.microsecondsSinceEpoch}',
              labelAr: 'قضاء يوم صيام (${e.reason} — ${e.hijriYear} هـ)',
              timestamp: ts,
            ),
          );
        }
        nextFasts.add(e.copyWith(completedDays: nextDone));
      } else {
        nextFasts.add(e);
      }
    }
    return copyWith(
      fastEntries: nextFasts,
      history: nextHistory.take(100).toList(growable: false),
    );
  }

  QadaState copyWith({
    Map<MissedPrayerType, int>? missedPrayers,
    List<QadaFastEntry>? fastEntries,
    List<QadaHistoryEntry>? history,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return QadaState(
      missedPrayers: missedPrayers ?? this.missedPrayers,
      fastEntries: fastEntries ?? this.fastEntries,
      history: history ?? this.history,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: (reminderHour ?? this.reminderHour).clamp(0, 23),
      reminderMinute: (reminderMinute ?? this.reminderMinute).clamp(0, 59),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'missedPrayers': {
      for (final p in MissedPrayerType.values) p.name: countFor(p),
    },
    'fastEntries': fastEntries.map((e) => e.toJson()).toList(growable: false),
    'history': history.map((h) => h.toJson()).toList(growable: false),
    'reminderEnabled': reminderEnabled,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
  };
}
