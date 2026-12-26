import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/memorization_repository.dart';
import '../domain/sm2_entities.dart';

@immutable
final class MemorizationReviewState {
  const MemorizationReviewState({
    this.items = const <int, SurahReviewItem>{},
    this.prefs = const MemorizationReviewPrefs(),
  });

  final Map<int, SurahReviewItem> items;
  final MemorizationReviewPrefs prefs;

  List<SurahReviewItem> dueToday(DateTime now) =>
      Sm2Scheduler.dueToday(items.values, now);

  MemorizationReviewState copyWith({
    Map<int, SurahReviewItem>? items,
    MemorizationReviewPrefs? prefs,
  }) {
    return MemorizationReviewState(
      items: items ?? this.items,
      prefs: prefs ?? this.prefs,
    );
  }
}

final memorizationRepositoryProvider = Provider<MemorizationRepository>((ref) {
  return MemorizationRepository(ref.watch(sharedPreferencesProvider));
});

final class MemorizationReviewNotifier
    extends Notifier<MemorizationReviewState> {
  @override
  MemorizationReviewState build() {
    final repo = ref.watch(memorizationRepositoryProvider);
    return MemorizationReviewState(
      items: repo.loadItems(),
      prefs: repo.loadPrefs(),
    );
  }

  Future<void> toggleSurah(int surahId, {DateTime? now}) async {
    final next = Map<int, SurahReviewItem>.from(state.items);
    if (next.containsKey(surahId)) {
      next.remove(surahId);
    } else {
      next[surahId] = SurahReviewItem.initial(surahId, now ?? DateTime.now());
    }
    state = state.copyWith(items: next);
    await ref.read(memorizationRepositoryProvider).saveItems(next);
  }

  Future<void> markSurahs(
    Iterable<int> surahIds, {
    required bool memorized,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final next = Map<int, SurahReviewItem>.from(state.items);
    for (final id in surahIds) {
      if (memorized) {
        next.putIfAbsent(id, () => SurahReviewItem.initial(id, ts));
      } else {
        next.remove(id);
      }
    }
    state = state.copyWith(items: next);
    await ref.read(memorizationRepositoryProvider).saveItems(next);
  }

  Future<SurahReviewItem> rateSurah(
    int surahId,
    MemorizationRating rating, {
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final current =
        state.items[surahId] ?? SurahReviewItem.initial(surahId, ts);
    final updated = Sm2Scheduler.review(item: current, rating: rating, now: ts);
    final next = Map<int, SurahReviewItem>.from(state.items)
      ..[surahId] = updated;
    state = state.copyWith(items: next);
    await ref.read(memorizationRepositoryProvider).saveItems(next);
    return updated;
  }

  Future<void> updateReminder({
    required bool enabled,
    int? hour,
    int? minute,
  }) async {
    final nextPrefs = state.prefs.copyWith(
      dailyReminderEnabled: enabled,
      reminderHour: hour,
      reminderMinute: minute,
    );
    state = state.copyWith(prefs: nextPrefs);
    await ref.read(memorizationRepositoryProvider).savePrefs(nextPrefs);
    unawaited(
      ref
          .read(adhanNotificationServiceProvider)
          .syncMemorizationReminder(
            enabled: nextPrefs.dailyReminderEnabled,
            hour: nextPrefs.reminderHour,
            minute: nextPrefs.reminderMinute,
            now: DateTime.now(),
          ),
    );
  }
}

final memorizationReviewProvider =
    NotifierProvider<MemorizationReviewNotifier, MemorizationReviewState>(
      MemorizationReviewNotifier.new,
    );
