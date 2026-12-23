import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/worship_repository.dart';
import '../domain/worship_entities.dart';

final worshipRepositoryProvider = Provider<WorshipRepository>(
  (ref) => WorshipRepository(ref.watch(sharedPreferencesProvider)),
);

/// Manages offline daily worship logs, blocks recording future dates, and
/// supports automatic linking with Khatmah daily wird completion.
final class WorshipTrackerNotifier
    extends Notifier<Map<String, DailyWorshipLog>> {
  @override
  Map<String, DailyWorshipLog> build() {
    return ref.watch(worshipRepositoryProvider).loadAll();
  }

  Future<bool> _saveForDate(
    DateTime date,
    DailyWorshipLog Function(DailyWorshipLog current) updater, {
    DateTime? nowOverride,
  }) async {
    final today = nowOverride ?? DateTime.now();
    if (WorshipCalculator.isFutureDate(date, today)) {
      return false;
    }
    final key = WorshipCalculator.dateKey(date);
    final current = state[key] ?? DailyWorshipLog(dateKey: key);
    final updated = updater(current);
    final next = Map<String, DailyWorshipLog>.from(state);
    if (updated.hasAnyActivity) {
      next[key] = updated;
    } else {
      next.remove(key);
    }
    state = next;
    await ref.read(worshipRepositoryProvider).saveAll(next);
    return true;
  }

  Future<bool> setFardStatus({
    required DateTime date,
    required TrackedFardPrayer prayer,
    required FardStatus status,
    DateTime? nowOverride,
  }) {
    return _saveForDate(
      date,
      (c) => c.withFardStatus(prayer, status),
      nowOverride: nowOverride,
    );
  }

  Future<bool> toggleSunnahRawatib(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(sunnahRawatib: !c.sunnahRawatib),
        nowOverride: nowOverride,
      );

  Future<bool> toggleDuha(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(duhaPrayer: !c.duhaPrayer),
        nowOverride: nowOverride,
      );

  Future<bool> toggleWitr(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(witrPrayer: !c.witrPrayer),
        nowOverride: nowOverride,
      );

  Future<bool> toggleQuranWird(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(quranWird: !c.quranWird),
        nowOverride: nowOverride,
      );

  Future<bool> markQuranWirdCompleted(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(quranWird: true),
        nowOverride: nowOverride,
      );

  Future<bool> toggleMorningAdhkar(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(morningAdhkar: !c.morningAdhkar),
        nowOverride: nowOverride,
      );

  Future<bool> toggleEveningAdhkar(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(eveningAdhkar: !c.eveningAdhkar),
        nowOverride: nowOverride,
      );

  Future<bool> toggleVoluntaryFasting(DateTime date, {DateTime? nowOverride}) =>
      _saveForDate(
        date,
        (c) => c.copyWith(voluntaryFasting: !c.voluntaryFasting),
        nowOverride: nowOverride,
      );

  /// Silently reloads state after Backup/Restore replaces SharedPreferences.
  void reload() {
    state = ref.read(worshipRepositoryProvider).loadAll();
  }

  /// Syncs Khatmah daily completion into today's worship log without blocking.
  void syncKhatmahWirdDone(DateTime today) {
    unawaited(markQuranWirdCompleted(today, nowOverride: today));
  }
}

final worshipTrackerProvider =
    NotifierProvider<WorshipTrackerNotifier, Map<String, DailyWorshipLog>>(
      WorshipTrackerNotifier.new,
    );
