import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/asma_repository.dart';
import '../domain/asma_entities.dart';

final asmaRepositoryProvider = Provider<AsmaRepository>((ref) {
  return AsmaRepository(prefs: ref.watch(sharedPreferencesProvider));
});

final asmaNamesProvider = FutureProvider<List<AllahName>>((ref) async {
  final result = await ref.watch(asmaRepositoryProvider).loadAll();
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final class AsmaFavoritesNotifier extends Notifier<Set<int>> {
  @override
  Set<int> build() {
    return ref.watch(asmaRepositoryProvider).loadFavorites();
  }

  Future<void> toggle(int id) async {
    final next = Set<int>.from(state);
    if (!next.add(id)) {
      next.remove(id);
    }
    state = next;
    await ref.read(asmaRepositoryProvider).saveFavorites(next);
  }
}

final asmaFavoritesProvider = NotifierProvider<AsmaFavoritesNotifier, Set<int>>(
  AsmaFavoritesNotifier.new,
);
