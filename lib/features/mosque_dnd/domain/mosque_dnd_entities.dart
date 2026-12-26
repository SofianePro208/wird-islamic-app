import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../prayer_times/domain/prayer_entities.dart';

/// Configuration for automatic Mosque Silent / Do Not Disturb mode.
@immutable
final class MosqueDndConfig {
  const MosqueDndConfig({
    this.enabled = false,
    this.delayMinutesAfterAdhan = 0,
    this.durationMinutes = 20,
    this.excludedPrayers = const <PrayerType>{},
  });

  factory MosqueDndConfig.fromJson(Map<String, dynamic> json) {
    final rawExcluded = json['excludedPrayers'] as List<dynamic>? ?? const [];
    final excluded = <PrayerType>{};
    for (final entry in rawExcluded) {
      if (entry is String) {
        for (final p in PrayerType.values) {
          if (p.name == entry) {
            excluded.add(p);
          }
        }
      }
    }
    final rawDelay = (json['delayMinutesAfterAdhan'] as num?)?.toInt() ?? 0;
    final rawDuration = (json['durationMinutes'] as num?)?.toInt() ?? 20;
    return MosqueDndConfig(
      enabled: json['enabled'] == true,
      delayMinutesAfterAdhan: rawDelay.clamp(0, 20),
      durationMinutes: supportedDurations.contains(rawDuration)
          ? rawDuration
          : 20,
      excludedPrayers: Set<PrayerType>.unmodifiable(excluded),
    );
  }

  static const List<int> supportedDurations = <int>[15, 20, 30, 45];
  static const List<int> supportedDelays = <int>[0, 5, 10, 15];

  final bool enabled;
  final int delayMinutesAfterAdhan;
  final int durationMinutes;
  final Set<PrayerType> excludedPrayers;

  static const List<PrayerType> obligatoryPrayers = <PrayerType>[
    PrayerType.fajr,
    PrayerType.dhuhr,
    PrayerType.asr,
    PrayerType.maghrib,
    PrayerType.isha,
  ];

  bool isPrayerIncluded(PrayerType prayer) =>
      obligatoryPrayers.contains(prayer) && !excludedPrayers.contains(prayer);

  MosqueDndConfig copyWith({
    bool? enabled,
    int? delayMinutesAfterAdhan,
    int? durationMinutes,
    Set<PrayerType>? excludedPrayers,
  }) {
    return MosqueDndConfig(
      enabled: enabled ?? this.enabled,
      delayMinutesAfterAdhan:
          delayMinutesAfterAdhan ?? this.delayMinutesAfterAdhan,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      excludedPrayers: excludedPrayers ?? this.excludedPrayers,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'enabled': enabled,
    'delayMinutesAfterAdhan': delayMinutesAfterAdhan,
    'durationMinutes': durationMinutes,
    'excludedPrayers': excludedPrayers.map((p) => p.name).toList()..sort(),
  };

  String toJsonString() => jsonEncode(toJson());

  /// Builds future silent/DND windows across rolling prayer schedules for the
  /// native Android `MosqueDndManager` alarm scheduler.
  List<Map<String, Object>> buildWindows({
    required List<DailyPrayerSchedule> schedules,
    required DateTime now,
  }) {
    if (!enabled) {
      return const <Map<String, Object>>[];
    }
    final windows = <Map<String, Object>>[];
    for (final day in schedules) {
      for (final prayer in obligatoryPrayers) {
        if (!isPrayerIncluded(prayer)) {
          continue;
        }
        final start = day
            .timeOf(prayer)
            .add(Duration(minutes: delayMinutesAfterAdhan));
        final end = start.add(Duration(minutes: durationMinutes));
        if (end.isAfter(now)) {
          final safeStart = start.isAfter(now)
              ? start
              : now.add(const Duration(seconds: 5));
          if (end.isAfter(safeStart)) {
            windows.add(<String, Object>{
              'key': '${prayer.name}_${start.toUtc().millisecondsSinceEpoch}',
              'prayerKey': prayer.name,
              'startMs': safeStart.toUtc().millisecondsSinceEpoch,
              'endMs': end.toUtc().millisecondsSinceEpoch,
            });
          }
        }
      }
    }
    windows.sort(
      (a, b) => (a['startMs']! as int).compareTo(b['startMs']! as int),
    );
    return windows;
  }

  /// Builds the full MethodChannel payload pushed to Android native code.
  Map<String, Object> toNativePayload({
    required List<DailyPrayerSchedule> schedules,
    required DateTime now,
  }) {
    return <String, Object>{
      'enabled': enabled,
      'delayMinutesAfterAdhan': delayMinutesAfterAdhan,
      'durationMinutes': durationMinutes,
      'excludedPrayers': excludedPrayers.map((p) => p.name).toList()..sort(),
      'windows': buildWindows(schedules: schedules, now: now),
    };
  }
}
