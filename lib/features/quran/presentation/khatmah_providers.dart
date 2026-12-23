import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../../worship_tracker/presentation/worship_providers.dart';
import '../data/khatmah_repository.dart';
import '../domain/khatmah_entities.dart';
import 'quran_providers.dart';

final khatmahRepositoryProvider = Provider<KhatmahRepository>((ref) {
  return KhatmahRepository(ref.watch(sharedPreferencesProvider));
});

final khatmahRangeBoundsProvider =
    FutureProvider.family<KhatmahRangeBounds?, ({int start, int end})>((
      ref,
      range,
    ) async {
      await ref.watch(quranSeedProvider.future);
      return ref
          .watch(khatmahRepositoryProvider)
          .resolveRangeBounds(
            db: ref.watch(appDatabaseProvider),
            startPage: range.start,
            endPage: range.end,
          );
    });

/// Manages creation, daily progress logging, Smart Catch-up redistribution,
/// and daily reminder synchronization for the active [KhatmahPlan].
final class KhatmahController extends Notifier<KhatmahPlan?> {
  @override
  KhatmahPlan? build() {
    final plan = ref.watch(khatmahRepositoryProvider).loadPlan();
    if (plan != null && plan.reminderEnabled && !plan.isCompleted) {
      unawaited(Future<void>.microtask(() => _syncReminder(plan)));
    }
    return plan;
  }

  Future<void> _saveAndSync(KhatmahPlan plan) async {
    await ref.read(khatmahRepositoryProvider).savePlan(plan);
    if (!ref.mounted) {
      return;
    }
    state = plan;
    await _syncReminder(plan);
  }

  Future<void> _syncReminder(KhatmahPlan? plan) async {
    final notifications = ref.read(adhanNotificationServiceProvider);
    final active = plan != null && plan.reminderEnabled && !plan.isCompleted;
    await notifications.syncKhatmahReminder(
      enabled: active,
      hour: plan?.reminderHour ?? 21,
      minute: plan?.reminderMinute ?? 0,
      now: DateTime.now(),
    );
  }

  Future<void> createByDays({
    required int totalDays,
    required DateTime today,
    bool reminderEnabled = false,
    int reminderHour = 21,
    int reminderMinute = 0,
  }) {
    final plan = KhatmahCalculator.createByDays(
      totalDays: totalDays,
      startDate: today,
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
    return _saveAndSync(plan);
  }

  Future<void> createByDailyPages({
    required int pagesPerDay,
    required DateTime today,
    bool reminderEnabled = false,
    int reminderHour = 21,
    int reminderMinute = 0,
  }) {
    final plan = KhatmahCalculator.createByDailyPages(
      pagesPerDay: pagesPerDay,
      startDate: today,
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
    return _saveAndSync(plan);
  }

  Future<void> markTodayCompleted(DateTime today) async {
    final current = state;
    if (current == null || current.isCompleted) {
      return;
    }
    final eval = KhatmahCalculator.evaluate(current, today);
    final range = eval.todayRange;
    if (range == null) {
      return;
    }
    final nextCompleted = range.endPage;
    await _saveAndSync(
      current.copyWith(
        completedPages: nextCompleted,
        completedAt: nextCompleted >= 604 ? today : null,
      ),
    );
    if (ref.mounted) {
      ref.read(worshipTrackerProvider.notifier).syncKhatmahWirdDone(today);
    }
  }

  Future<void> setCompletedPages(int pages, {required DateTime today}) async {
    final current = state;
    if (current == null) {
      return;
    }
    final safePages = pages.clamp(0, 604);
    await _saveAndSync(
      current.copyWith(
        completedPages: safePages,
        anchorCompletedPages: current.anchorCompletedPages > safePages
            ? safePages
            : current.anchorCompletedPages,
        completedAt: safePages >= 604 ? today : null,
        clearCompletedAt: safePages < 604,
      ),
    );
  }

  Future<void> applySmartCatchUp(
    DateTime today, {
    int? newRemainingDays,
  }) async {
    final current = state;
    if (current == null) {
      return;
    }
    final rebalanced = KhatmahCalculator.smartCatchUp(
      current,
      today,
      newRemainingDays: newRemainingDays,
    );
    await _saveAndSync(rebalanced);
  }

  Future<void> updateReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    final current = state;
    if (current == null) {
      return;
    }
    await _saveAndSync(
      current.copyWith(
        reminderEnabled: enabled,
        reminderHour: hour,
        reminderMinute: minute,
      ),
    );
  }

  Future<void> deletePlan() async {
    await ref.read(khatmahRepositoryProvider).clearPlan();
    if (!ref.mounted) {
      return;
    }
    state = null;
    await _syncReminder(null);
  }
}

final khatmahProvider = NotifierProvider<KhatmahController, KhatmahPlan?>(
  KhatmahController.new,
);
