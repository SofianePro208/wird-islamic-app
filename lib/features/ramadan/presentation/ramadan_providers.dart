import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/ramadan_repository.dart';
import '../domain/ramadan_entities.dart';

final ramadanRepositoryProvider = Provider<RamadanRepository>((ref) {
  return RamadanRepository(ref.watch(sharedPreferencesProvider));
});

@immutable
final class RamadanState {
  const RamadanState({
    this.prefs = const RamadanPrefs(),
    this.targetHijriYear = 1448,
    this.logs = const <int, RamadanDayLog>{},
  });

  final RamadanPrefs prefs;
  final int targetHijriYear;
  final Map<int, RamadanDayLog> logs;

  RamadanDayLog logForDay(int day) =>
      logs[day] ?? RamadanDayLog(hijriDay: day.clamp(1, 30));

  int get totalCompletedActs =>
      logs.values.fold<int>(0, (sum, l) => sum + l.completedCount);

  RamadanState copyWith({
    RamadanPrefs? prefs,
    int? targetHijriYear,
    Map<int, RamadanDayLog>? logs,
  }) {
    return RamadanState(
      prefs: prefs ?? this.prefs,
      targetHijriYear: targetHijriYear ?? this.targetHijriYear,
      logs: logs ?? this.logs,
    );
  }
}

final class RamadanNotifier extends Notifier<RamadanState> {
  @override
  RamadanState build() {
    final repo = ref.watch(ramadanRepositoryProvider);
    final hijriOffset = ref.watch(
      userPreferencesProvider.select((p) => p.hijriOffsetDays),
    );
    final prefs = repo.loadPrefs();
    final targetYear = ImsakiyahCalculator.targetRamadanHijriYear(
      DateTime.now(),
      hijriOffsetDays: hijriOffset,
    );
    return RamadanState(
      prefs: prefs,
      targetHijriYear: targetYear,
      logs: repo.loadLogs(targetYear),
    );
  }

  Future<void> setManualPreview({required bool enabled}) async {
    final nextPrefs = state.prefs.copyWith(manualPreviewEnabled: enabled);
    state = state.copyWith(prefs: nextPrefs);
    await ref.read(ramadanRepositoryProvider).savePrefs(nextPrefs);
  }

  Future<void> toggleDayField(int hijriDay, String field) async {
    final safeDay = hijriDay.clamp(1, 30);
    final current = state.logForDay(safeDay);
    final updated = switch (field) {
      'tarawih' => current.copyWith(tarawihDone: !current.tarawihDone),
      'qiyam' => current.copyWith(qiyamDone: !current.qiyamDone),
      'sadaqah' => current.copyWith(sadaqahDone: !current.sadaqahDone),
      'extra' => current.copyWith(extraGoodDeed: !current.extraGoodDeed),
      _ => current,
    };
    final nextLogs = Map<int, RamadanDayLog>.from(state.logs)
      ..[safeDay] = updated;
    state = state.copyWith(logs: nextLogs);
    await ref
        .read(ramadanRepositoryProvider)
        .saveLogs(state.targetHijriYear, nextLogs);
  }
}

final ramadanProvider = NotifierProvider<RamadanNotifier, RamadanState>(
  RamadanNotifier.new,
);

/// `true` when today is actually in Ramadan (with Hijri offset) OR manual
/// preview mode is enabled.
final isRamadanActiveProvider = Provider<bool>((ref) {
  final hijriOffset = ref.watch(
    userPreferencesProvider.select((p) => p.hijriOffsetDays),
  );
  final manualPreview = ref.watch(
    ramadanProvider.select((s) => s.prefs.manualPreviewEnabled),
  );
  final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
  return ImsakiyahCalculator.isRamadanActive(
    now: now,
    hijriOffsetDays: hijriOffset,
    manualPreviewEnabled: manualPreview,
  );
});

/// Full 29/30-day offline Imsakiyah for active city, calculation method,
/// madhab, manual offsets, and Hijri sighting offset.
final ramadanImsakiyahProvider = Provider<List<ImsakiyahDayRow>>((ref) {
  final calc = ref.watch(prayerCalculatorProvider);
  final prayerState = ref.watch(prayerTimesProvider);
  final userPrefs = ref.watch(userPreferencesProvider);
  final ramadanState = ref.watch(ramadanProvider);
  return ImsakiyahCalculator.buildImsakiyah(
    calculator: calc,
    location: prayerState.settings.location,
    method: userPrefs.calculationMethod,
    madhab: userPrefs.madhab,
    offsets: prayerState.settings.offsets,
    hijriOffsetDays: userPrefs.hijriOffsetDays,
    ramadanHijriYear: ramadanState.targetHijriYear,
    imsakOffsetMinutes: ramadanState.prefs.imsakOffsetMinutes,
  );
});
