import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/providers/core_providers.dart';
import '../data/drift_quran_repository.dart';
import '../domain/quran_entities.dart';
import '../domain/quran_repository.dart';

final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return DriftQuranRepository(db: ref.watch(appDatabaseProvider));
});

/// Ensures the official Tanzil v1.1 Quran & FTS5 index are seeded once in a
/// background isolate before index/reader queries execute.
final quranSeedProvider = FutureProvider<void>((ref) async {
  final result = await ref.watch(quranRepositoryProvider).ensureSeeded();
  result.when(success: (_) {}, failure: (failure) => throw failure);
});

final surahsProvider = FutureProvider<List<SurahInfo>>((ref) async {
  await ref.watch(quranSeedProvider.future);
  final result = await ref.watch(quranRepositoryProvider).getSurahs();
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final juzListProvider = FutureProvider<List<JuzSummary>>((ref) async {
  await ref.watch(quranSeedProvider.future);
  final result = await ref.watch(quranRepositoryProvider).getJuzList();
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final hizbListProvider = FutureProvider<List<HizbSummary>>((ref) async {
  await ref.watch(quranSeedProvider.future);
  final result = await ref.watch(quranRepositoryProvider).getHizbList();
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final mushafPageProvider = FutureProvider.family<MushafPageData, int>((
  ref,
  pageNumber,
) async {
  await ref.watch(quranSeedProvider.future);
  final result = await ref.watch(quranRepositoryProvider).getPage(pageNumber);
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final quranBookmarksProvider = StreamProvider<List<QuranBookmark>>((ref) {
  return ref.watch(quranRepositoryProvider).watchBookmarks();
});

/// Persists preferred Quran reading layout (Mushaf page vs scrollable ayah list).
final class QuranReadingModeNotifier extends Notifier<QuranReadingMode> {
  static const _kKey = 'quran_reading_mode';

  @override
  QuranReadingMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_kKey);
    return QuranReadingMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => QuranReadingMode.mushafPage,
    );
  }

  Future<void> setMode(QuranReadingMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_kKey, mode.name);
  }
}

final quranReadingModeProvider =
    NotifierProvider<QuranReadingModeNotifier, QuranReadingMode>(
      QuranReadingModeNotifier.new,
    );

/// Persists preferred Mushaf paper surface style.
final class QuranPaperStyleNotifier extends Notifier<QuranPaperStyle> {
  static const _kKey = 'quran_paper_style';

  @override
  QuranPaperStyle build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_kKey);
    return QuranPaperStyle.values.firstWhere(
      (style) => style.name == saved,
      orElse: () => QuranPaperStyle.themeDefault,
    );
  }

  Future<void> setStyle(QuranPaperStyle style) async {
    state = style;
    await ref.read(sharedPreferencesProvider).setString(_kKey, style.name);
  }
}

final quranPaperStyleProvider =
    NotifierProvider<QuranPaperStyleNotifier, QuranPaperStyle>(
      QuranPaperStyleNotifier.new,
    );

/// Manages live debounced FTS5 Quran search state.
final class QuranSearchState {
  const QuranSearchState({
    this.query = '',
    this.hits = const <QuranSearchHit>[],
    this.isLoading = false,
    this.failure,
  });

  final String query;
  final List<QuranSearchHit> hits;
  final bool isLoading;
  final Failure? failure;
}

final class QuranSearchNotifier extends Notifier<QuranSearchState> {
  int _generation = 0;

  @override
  QuranSearchState build() => const QuranSearchState();

  Future<void> search(String rawQuery) async {
    final generation = ++_generation;
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      state = const QuranSearchState();
      return;
    }

    state = QuranSearchState(query: trimmed, isLoading: true);
    try {
      await ref.read(quranSeedProvider.future);
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      state = QuranSearchState(query: trimmed, failure: failure);
      return;
    }
    final result = await ref.read(quranRepositoryProvider).searchAyahs(trimmed);

    if (!ref.mounted || generation != _generation) {
      return;
    }

    result.when(
      success: (hits) {
        state = QuranSearchState(query: trimmed, hits: hits);
      },
      failure: (failure) {
        state = QuranSearchState(query: trimmed, failure: failure);
      },
    );
  }

  void clear() {
    _generation++;
    state = const QuranSearchState();
  }
}

final quranSearchProvider =
    NotifierProvider<QuranSearchNotifier, QuranSearchState>(
      QuranSearchNotifier.new,
    );

/// Small convenience helper for bookmark mutations with failure surfacing.
final quranBookmarkActionsProvider = Provider<QuranBookmarkActions>((ref) {
  return QuranBookmarkActions(ref.watch(quranRepositoryProvider));
});

final class QuranBookmarkActions {
  const QuranBookmarkActions(this._repo);

  final QuranRepository _repo;

  Future<Result<void>> save({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
  }) {
    return _repo.saveBookmark(
      surahId: surahId,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      colorHex: colorHex,
      note: note,
    );
  }

  Future<Result<void>> deleteById(int id) => _repo.deleteBookmark(id);

  Future<Result<void>> deleteByAyah({
    required int surahId,
    required int ayahNumber,
  }) {
    return _repo.deleteBookmarkByAyah(surahId: surahId, ayahNumber: ayahNumber);
  }
}
