import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/hadith_repository.dart';
import '../domain/hadith_entities.dart';

final hadithRepositoryProvider = Provider<HadithRepository>((ref) {
  return HadithRepository(prefs: ref.watch(sharedPreferencesProvider));
});

final nawawiHadithsProvider = FutureProvider<List<NawawiHadith>>((ref) async {
  final result = await ref.watch(hadithRepositoryProvider).loadAll();
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final dailyHadithProvider = Provider<NawawiHadith?>((ref) {
  final hadiths = ref.watch(nawawiHadithsProvider).asData?.value;
  if (hadiths == null || hadiths.isEmpty) {
    return null;
  }
  final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
  return DailyHadithSelector.selectForDate(hadiths, now);
});

final class HadithFavoritesNotifier extends Notifier<Set<int>> {
  @override
  Set<int> build() {
    return ref.watch(hadithRepositoryProvider).loadFavorites();
  }

  Future<void> toggle(int id) async {
    final next = Set<int>.from(state);
    if (!next.add(id)) {
      next.remove(id);
    }
    state = next;
    await ref.read(hadithRepositoryProvider).saveFavorites(next);
  }
}

final hadithFavoritesProvider =
    NotifierProvider<HadithFavoritesNotifier, Set<int>>(
      HadithFavoritesNotifier.new,
    );
