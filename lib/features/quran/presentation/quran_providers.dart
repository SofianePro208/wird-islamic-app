import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../data/drift_quran_repository.dart';
import '../domain/quran_entities.dart';
import '../domain/quran_repository.dart';

final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return DriftQuranRepository(db: ref.watch(appDatabaseProvider));
});

/// Persists active Mushaf narration (`hafs` default or `warsh`).
///
/// Switching to Warsh automatically sets audio preference to Warsh so audio
/// recitation stays naturally aligned in Surah mode with zero 404 mismatches.
final class QuranRiwayahNotifier extends Notifier<QuranRiwayah> {
  static const _kKey = 'quran_riwayah';

  @override
  QuranRiwayah build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_kKey);
    return QuranRiwayah.fromKey(saved);
  }

  Future<void> setRiwayah(QuranRiwayah riwayah) async {
    state = riwayah;
    await ref.read(sharedPreferencesProvider).setString(_kKey, riwayah.name);
    if (riwayah == QuranRiwayah.warsh) {
      await ref
          .read(userPreferencesProvider.notifier)
          .setAudioRiwayah(AudioRiwayahPreference.warsh);
    }
  }
}

final quranRiwayahProvider =
    NotifierProvider<QuranRiwayahNotifier, QuranRiwayah>(
      QuranRiwayahNotifier.new,
    );

/// Returns true when [cause] looks like a SQLite corruption, schema, lock,
/// or incomplete database file error that can be fixed by recreating the DB.
bool isRecoverableDatabaseError(Object? cause) {
  if (cause == null) {
    return false;
  }
  final text = cause.toString().toLowerCase();
  const indicators = <String>[
    'sqlite',
    'database',
    'notadb',
    'corrupt',
    'malformed',
    'disk i/o',
    'readonly',
    'locked',
    'busy',
    'no such table',
    'no such module',
    'no such column',
    'unable to open',
    'constraint',
  ];
  return indicators.any(text.contains);
}

/// Ensures the official Tanzil v1.1 Quran and best available search index
/// (`FTS5` -> `FTS4` -> indexed `LIKE`) are seeded once in a background isolate.
///
/// If initialization hits a corrupted or incomplete on-device SQLite file,
/// automatically closes and deletes the broken database file once so retry
/// succeeds cleanly without getting stuck on a locked/corrupt file.
final class QuranSeedNotifier extends AsyncNotifier<void> {
  bool _autoResetAttempted = false;

  @override
  Future<void> build() async {
    final result = await ref.watch(quranRepositoryProvider).ensureSeeded();
    if (result.isSuccess) {
      return;
    }

    final failure = result.failureOrNull!;
    final db = ref.read(appDatabaseProvider);
    if (!_autoResetAttempted &&
        db.usesLocalFile &&
        isRecoverableDatabaseError(failure.cause)) {
      _autoResetAttempted = true;
      await _closeAndDeleteLocalDb(db);
      if (!ref.mounted) {
        throw failure;
      }
      ref.invalidate(appDatabaseProvider);
      final retryResult = await ref
          .read(quranRepositoryProvider)
          .ensureSeeded();
      retryResult.when(
        success: (_) {},
        failure: (retryFailure) => throw retryFailure,
      );
      return;
    }

    throw failure;
  }

  Future<void> _closeAndDeleteLocalDb(AppDatabase db) async {
    try {
      await db.close();
    } on Object {
      // Proceed to remove broken database files even if close() throws.
    }
    try {
      await AppDatabase.deleteLocalDatabaseFiles();
    } on Object {
      // Let the fresh retry surface any filesystem error clearly.
    }
  }

  /// Retries Quran seeding, resetting the local DB file first if the previous
  /// attempt failed due to a recoverable SQLite/file error.
  Future<void> retry() async {
    final previousError = state.error;
    final db = ref.read(appDatabaseProvider);
    final shouldReset =
        db.usesLocalFile &&
        previousError is Failure &&
        isRecoverableDatabaseError(previousError.cause);

    state = const AsyncLoading<void>();
    if (shouldReset) {
      await _closeAndDeleteLocalDb(db);
      if (!ref.mounted) {
        return;
      }
      ref.invalidate(appDatabaseProvider);
      return;
    }
    ref.invalidateSelf();
  }
}

final quranSeedProvider = AsyncNotifierProvider<QuranSeedNotifier, void>(
  QuranSeedNotifier.new,
);

/// Lazily seeds the official KFGQPC Warsh v10 dataset (6,214 ayahs) once
/// requested so Hafs-only users incur zero startup overhead.
final quranWarshSeedProvider = FutureProvider<void>((ref) async {
  await ref.watch(quranSeedProvider.future);
  final result = await ref.watch(quranRepositoryProvider).ensureWarshSeeded();
  result.when(success: (_) {}, failure: (failure) => throw failure);
});

final activeQuranSeedProvider = FutureProvider<void>((ref) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  if (riwayah == QuranRiwayah.warsh) {
    await ref.watch(quranWarshSeedProvider.future);
  } else {
    await ref.watch(quranSeedProvider.future);
  }
});

final surahsProvider = FutureProvider<List<SurahInfo>>((ref) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  await ref.watch(activeQuranSeedProvider.future);
  final result = await ref
      .watch(quranRepositoryProvider)
      .getSurahs(riwayah: riwayah);
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final juzListProvider = FutureProvider<List<JuzSummary>>((ref) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  await ref.watch(activeQuranSeedProvider.future);
  final result = await ref
      .watch(quranRepositoryProvider)
      .getJuzList(riwayah: riwayah);
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final hizbListProvider = FutureProvider<List<HizbSummary>>((ref) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  await ref.watch(activeQuranSeedProvider.future);
  final result = await ref
      .watch(quranRepositoryProvider)
      .getHizbList(riwayah: riwayah);
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

final hizbQuarterListProvider = FutureProvider<List<HizbQuarterSummary>>((
  ref,
) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  await ref.watch(activeQuranSeedProvider.future);
  final result = await ref
      .watch(quranRepositoryProvider)
      .getHizbQuarterList(riwayah: riwayah);
  return result.when(
    success: (data) => data,
    failure: (failure) => throw failure,
  );
});

/// Controls whether tapping an ayah opens the quick action bar immediately
/// (`true`, default) or requires a long-press (`false`).
final class QuranAyahSingleTapNotifier extends Notifier<bool> {
  static const _kKey = 'quran_ayah_single_tap';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_kKey) ?? true;

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_kKey, enabled);
  }
}

final quranAyahSingleTapProvider =
    NotifierProvider<QuranAyahSingleTapNotifier, bool>(
      QuranAyahSingleTapNotifier.new,
    );

final mushafPageProvider = FutureProvider.family<MushafPageData, int>((
  ref,
  pageNumber,
) async {
  final riwayah = ref.watch(quranRiwayahProvider);
  await ref.watch(activeQuranSeedProvider.future);
  final result = await ref
      .watch(quranRepositoryProvider)
      .getPage(pageNumber, riwayah: riwayah);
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

/// Persists whether the screen stays awake while viewing the Mushaf reader.
final class QuranWakelockNotifier extends Notifier<bool> {
  static const _kKey = 'quran_keep_screen_on';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_kKey) ?? false;

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_kKey, enabled);
  }
}

final quranWakelockProvider = NotifierProvider<QuranWakelockNotifier, bool>(
  QuranWakelockNotifier.new,
);

/// Masking strategy used in Mushaf Hifz (memorization testing) mode.
enum HifzMaskMode {
  full('إخفاء كامل'),
  firstTwoWords('أول كلمتين');

  const HifzMaskMode(this.labelAr);
  final String labelAr;
}

/// Pure helper managing memorization hide/reveal rendering for ayahs.
abstract final class MemorizationMaskHelper {
  static String keyFor(int surahId, int ayahNumber) => '$surahId:$ayahNumber';

  /// Returns the masked placeholder text for a hidden ayah, optionally showing
  /// only its opening word as a gentle memorization cue.
  static String maskedText(String uthmaniText, {required bool showFirstWord}) {
    final trimmed = uthmaniText.trim();
    if (!showFirstWord || trimmed.isEmpty) {
      return '• • • • •';
    }
    final firstWord = trimmed.split(RegExp(r'\s+')).first;
    return '$firstWord  • • •';
  }

  /// Returns the masked text for [mode]: either fully blurred/masked or
  /// revealing the opening two words (or opening word for very short ayahs).
  static String maskedTextForMode(
    String uthmaniText, {
    required HifzMaskMode mode,
  }) {
    final trimmed = uthmaniText.trim();
    if (mode == HifzMaskMode.full || trimmed.isEmpty) {
      return '◌  • • • • •';
    }
    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length <= 2) {
      return '${words.first}  • • •';
    }
    return '${words[0]} ${words[1]}  • • •';
  }
}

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
    final riwayah = ref.read(quranRiwayahProvider);
    try {
      await ref.read(activeQuranSeedProvider.future);
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      state = QuranSearchState(query: trimmed, failure: failure);
      return;
    }
    final result = await ref
        .read(quranRepositoryProvider)
        .searchAyahs(trimmed, riwayah: riwayah);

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
  return QuranBookmarkActions(
    ref.watch(quranRepositoryProvider),
    ref.watch(quranRiwayahProvider),
  );
});

final class QuranBookmarkActions {
  const QuranBookmarkActions(this._repo, this._defaultRiwayah);

  final QuranRepository _repo;
  final QuranRiwayah _defaultRiwayah;

  Future<Result<void>> save({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
    QuranRiwayah? riwayah,
  }) {
    return _repo.saveBookmark(
      surahId: surahId,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      colorHex: colorHex,
      note: note,
      riwayah: riwayah ?? _defaultRiwayah,
    );
  }

  Future<Result<void>> deleteById(int id) => _repo.deleteBookmark(id);

  Future<Result<void>> deleteByAyah({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah? riwayah,
  }) {
    return _repo.deleteBookmarkByAyah(
      surahId: surahId,
      ayahNumber: ayahNumber,
      riwayah: riwayah ?? _defaultRiwayah,
    );
  }
}
