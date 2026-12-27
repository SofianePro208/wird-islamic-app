import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../quran/domain/audio_entities.dart';
import '../data/kids_repository.dart';
import '../domain/kids_entities.dart';

final kidsRepositoryProvider = Provider<KidsRepository>((ref) {
  return KidsRepository(ref.watch(sharedPreferencesProvider));
});

final class KidsProgressNotifier extends Notifier<KidsProgress> {
  @override
  KidsProgress build() {
    return ref.watch(kidsRepositoryProvider).loadProgress();
  }

  Future<void> toggleSurahCompleted(int surahId) async {
    if (surahId < 78 || surahId > 114) {
      return;
    }
    final next = Set<int>.of(state.completedSurahIds);
    if (!next.remove(surahId)) {
      next.add(surahId);
    }
    state = state.copyWith(completedSurahIds: Set<int>.unmodifiable(next));
    await ref.read(kidsRepositoryProvider).saveProgress(state);
  }

  /// Records a tap on a kid's daily dhikr card; returns `true` when it finishes now.
  Future<bool> tapDhikr(KidDhikr dhikr) async {
    if (state.completedDhikrIds.contains(dhikr.id)) {
      return false;
    }
    final counts = Map<String, int>.of(state.dhikrTapCounts);
    final nextCount = (counts[dhikr.id] ?? 0) + 1;
    counts[dhikr.id] = nextCount;
    final doneNow = nextCount >= dhikr.targetCount;
    final completed = Set<String>.of(state.completedDhikrIds);
    if (doneNow) {
      completed.add(dhikr.id);
    }
    state = state.copyWith(
      dhikrTapCounts: Map<String, int>.unmodifiable(counts),
      completedDhikrIds: Set<String>.unmodifiable(completed),
    );
    await ref.read(kidsRepositoryProvider).saveProgress(state);
    return doneNow;
  }

  Future<void> resetDhikrCounts() async {
    state = state.copyWith(
      completedDhikrIds: const <String>{},
      dhikrTapCounts: const <String, int>{},
    );
    await ref.read(kidsRepositoryProvider).saveProgress(state);
  }
}

final kidsProgressProvider =
    NotifierProvider<KidsProgressNotifier, KidsProgress>(
      KidsProgressNotifier.new,
    );

final class SelectedMuallimReciterNotifier extends Notifier<QuranReciter> {
  @override
  QuranReciter build() {
    final id = ref.watch(kidsRepositoryProvider).loadSelectedReciterId();
    return KidsMuallimCatalog.byId(id);
  }

  Future<void> select(QuranReciter reciter) async {
    state = reciter;
    await ref.read(kidsRepositoryProvider).saveSelectedReciterId(reciter.id);
  }
}

final selectedMuallimReciterProvider =
    NotifierProvider<SelectedMuallimReciterNotifier, QuranReciter>(
      SelectedMuallimReciterNotifier.new,
    );
