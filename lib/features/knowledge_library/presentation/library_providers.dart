import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/library_repository.dart';
import '../domain/library_entities.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(ref.watch(sharedPreferencesProvider));
});

final knowledgeLibraryDataProvider = FutureProvider<KnowledgeLibraryData>((
  ref,
) {
  return ref.watch(libraryRepositoryProvider).loadAll();
});

final class LibraryFavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    return ref.watch(libraryRepositoryProvider).loadFavorites();
  }

  Future<void> toggle(String favKey) async {
    final next = Set<String>.of(state);
    if (!next.remove(favKey)) {
      next.add(favKey);
    }
    state = Set<String>.unmodifiable(next);
    await ref.read(libraryRepositoryProvider).saveFavorites(state);
  }
}

final libraryFavoritesProvider =
    NotifierProvider<LibraryFavoritesNotifier, Set<String>>(
      LibraryFavoritesNotifier.new,
    );

final class LastSeerahChapterNotifier extends Notifier<String?> {
  @override
  String? build() {
    return ref.watch(libraryRepositoryProvider).loadLastSeerahChapterId();
  }

  Future<void> setLastRead(String chapterId) async {
    state = chapterId;
    await ref
        .read(libraryRepositoryProvider)
        .saveLastSeerahChapterId(chapterId);
  }
}

final lastSeerahChapterProvider =
    NotifierProvider<LastSeerahChapterNotifier, String?>(
      LastSeerahChapterNotifier.new,
    );
