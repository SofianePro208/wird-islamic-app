import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/qada_repository.dart';
import '../domain/qada_entities.dart';

final qadaRepositoryProvider = Provider<QadaRepository>((ref) {
  return QadaRepository(ref.watch(sharedPreferencesProvider));
});

final class QadaNotifier extends Notifier<QadaState> {
  @override
  QadaState build() {
    return ref.watch(qadaRepositoryProvider).load();
  }

  Future<void> _commit(QadaState next) async {
    state = next;
    await ref.read(qadaRepositoryProvider).save(next);
  }

  Future<void> adjustPrayer(
    MissedPrayerType type,
    int delta, {
    bool recordCompletion = false,
  }) {
    return _commit(
      state.adjustPrayer(type, delta, recordCompletion: recordCompletion),
    );
  }

  Future<void> addFastEntry({
    required int totalDays,
    required String reason,
    required int hijriYear,
    String note = '',
  }) {
    final now = DateTime.now();
    final safeDays = totalDays.clamp(1, 3650);
    final entry = QadaFastEntry(
      id: 'qfe_${now.microsecondsSinceEpoch}',
      totalDays: safeDays,
      completedDays: 0,
      reason: reason.trim().isEmpty ? 'عذر شرعي' : reason.trim(),
      hijriYear: hijriYear.clamp(1300, 1600),
      note: note.trim(),
      createdAt: now,
    );
    return _commit(state.copyWith(fastEntries: [entry, ...state.fastEntries]));
  }

  Future<void> adjustFastCompleted(String entryId, int delta) {
    return _commit(state.adjustFastCompleted(entryId, delta));
  }

  Future<void> deleteFastEntry(String entryId) {
    return _commit(
      state.copyWith(
        fastEntries: state.fastEntries
            .where((e) => e.id != entryId)
            .toList(growable: false),
      ),
    );
  }

  Future<void> updateReminder({
    required bool enabled,
    int? hour,
    int? minute,
  }) async {
    final next = state.copyWith(
      reminderEnabled: enabled,
      reminderHour: hour,
      reminderMinute: minute,
    );
    await _commit(next);
    unawaited(
      ref
          .read(adhanNotificationServiceProvider)
          .syncQadaReminder(
            enabled: next.reminderEnabled,
            hour: next.reminderHour,
            minute: next.reminderMinute,
            now: DateTime.now(),
          ),
    );
  }
}

final qadaProvider = NotifierProvider<QadaNotifier, QadaState>(
  QadaNotifier.new,
);
