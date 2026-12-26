import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/domain/prayer_entities.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/mosque_dnd_repository.dart';
import '../domain/mosque_dnd_entities.dart';

final mosqueDndRepositoryProvider = Provider<MosqueDndRepository>((ref) {
  return MosqueDndRepository(ref.watch(sharedPreferencesProvider));
});

@immutable
final class MosqueDndState {
  const MosqueDndState({
    required this.config,
    this.hasPermission = false,
    this.isCurrentlySilenced = false,
  });

  final MosqueDndConfig config;
  final bool hasPermission;
  final bool isCurrentlySilenced;

  MosqueDndState copyWith({
    MosqueDndConfig? config,
    bool? hasPermission,
    bool? isCurrentlySilenced,
  }) {
    return MosqueDndState(
      config: config ?? this.config,
      hasPermission: hasPermission ?? this.hasPermission,
      isCurrentlySilenced: isCurrentlySilenced ?? this.isCurrentlySilenced,
    );
  }
}

class MosqueDndController extends Notifier<MosqueDndState> {
  @override
  MosqueDndState build() {
    final repo = ref.watch(mosqueDndRepositoryProvider);
    final config = repo.load();
    Future<void>.microtask(refreshStatus);
    return MosqueDndState(config: config);
  }

  Future<void> refreshStatus() async {
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final granted = await bridge.hasDndPermission();
    final silenced = await bridge.isMosqueSilenced();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      hasPermission: granted,
      isCurrentlySilenced: silenced,
    );
  }

  Future<bool> requestPermission() =>
      ref.read(wirdPlatformBridgeProvider).requestDndPermission();

  Future<void> updateConfig(MosqueDndConfig next) async {
    await ref.read(mosqueDndRepositoryProvider).save(next);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(config: next);
    await syncWithSchedules();
  }

  Future<void> togglePrayerExcluded(PrayerType prayer) async {
    final nextExcluded = Set<PrayerType>.from(state.config.excludedPrayers);
    if (!nextExcluded.add(prayer)) {
      nextExcluded.remove(prayer);
    }
    await updateConfig(
      state.config.copyWith(
        excludedPrayers: Set<PrayerType>.unmodifiable(nextExcluded),
      ),
    );
  }

  Future<bool> restoreNow() async {
    final ok = await ref.read(wirdPlatformBridgeProvider).restoreDndNow();
    await refreshStatus();
    return ok;
  }

  Future<void> syncWithSchedules({List<DailyPrayerSchedule>? schedules}) async {
    final config = ref.read(mosqueDndRepositoryProvider).load();
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final now = DateTime.now();
    final targetSchedules = schedules ?? _computeRollingSchedules(now: now);
    final payload = config.toNativePayload(
      schedules: targetSchedules,
      now: now,
    );
    await bridge.configureMosqueDnd(payload);
    await refreshStatus();
  }

  List<DailyPrayerSchedule> _computeRollingSchedules({required DateTime now}) {
    final calc = ref.read(prayerCalculatorProvider);
    final prayerState = ref.read(prayerTimesProvider);
    final prefs = ref.read(userPreferencesProvider);
    return calc.calculateRollingDays(
      startDate: prayerState.schedule.date,
      days: 7,
      location: prayerState.settings.location,
      method: prefs.calculationMethod,
      madhab: prefs.madhab,
      offsets: prayerState.settings.offsets,
      ramadanUmmAlQuraPlus30: prayerState.settings.ramadanUmmAlQuraPlus30,
    );
  }
}

final mosqueDndProvider = NotifierProvider<MosqueDndController, MosqueDndState>(
  MosqueDndController.new,
);
