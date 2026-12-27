import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../../audio_library/presentation/audio_library_providers.dart';
import '../../live_radio/presentation/radio_providers.dart';
import '../data/android_auto_media_tree.dart';
import '../data/audio_download_manager.dart';
import '../data/ayah_audio_cache_manager.dart';
import '../data/ayat_timing_repository.dart';
import '../data/drift_tafsir_repository.dart';
import '../data/quran_audio_handler.dart';
import '../domain/audio_entities.dart';
import '../domain/tafsir_entities.dart';
import '../domain/tafsir_repository.dart';

final tafsirRepositoryProvider = Provider<TafsirRepository>((ref) {
  return DriftTafsirRepository(
    db: ref.watch(appDatabaseProvider),
    dioClient: ref.watch(dioClientProvider),
  );
});

final audioDownloadManagerProvider = Provider<AudioDownloadManager>((ref) {
  return AudioDownloadManager(dioClient: ref.watch(dioClientProvider));
});

final ayahAudioCacheManagerProvider = Provider<AyahAudioCacheManager>((ref) {
  return AyahAudioCacheManager(dioClient: ref.watch(dioClientProvider));
});

final ayatTimingRepositoryProvider = Provider<AyatTimingRepository>((ref) {
  return AyatTimingRepository(dioClient: ref.watch(dioClientProvider));
});

/// Overridden in `main()` after `AudioService.init`; falls back to a standalone
/// [QuranAudioHandler] cleanly if uninitialized (e.g. during tests).
final quranAudioHandlerProvider = Provider<QuranAudioHandler>((ref) {
  final cache = ref.watch(reciterPortraitCacheProvider);
  final handler = QuranAudioHandler(
    downloadManager: ref.watch(audioDownloadManagerProvider),
    timingRepository: ref.watch(ayatTimingRepositoryProvider),
    ayahCacheManager: ref.watch(ayahAudioCacheManagerProvider),
    portraitFileResolver: (reciter) async {
      final file = await cache.resolvePortrait(reciter);
      return file != null ? Uri.file(file.path) : null;
    },
    onPositionSaved: (reciterId, surahId, position, duration) {
      unawaited(
        ref
            .read(audioLibraryProvider.notifier)
            .saveResumePosition(
              reciterId: reciterId,
              surahId: surahId,
              position: position,
              duration: duration,
            ),
      );
    },
    mediaTreeBuilder: () {
      final lib = ref.read(audioLibraryProvider);
      final radioFavs = ref.read(radioFavoritesProvider);
      return AndroidAutoMediaTree(
        favoriteReciterIds: lib.favoriteReciterIds,
        favoriteRadioIds: radioFavs,
        playlists: lib.playlists,
      );
    },
  );
  ref.onDispose(() {
    unawaited(handler.dispose());
  });
  return handler;
});

final audioSnapshotProvider = StreamProvider<QuranAudioSnapshot>((ref) async* {
  final handler = ref.watch(quranAudioHandlerProvider);
  yield handler.snapshot;
  yield* handler.snapshotStream;
});

final activeTafsirSlugProvider =
    NotifierProvider<ActiveTafsirSlugNotifier, String>(
      ActiveTafsirSlugNotifier.new,
    );

final class ActiveTafsirSlugNotifier extends Notifier<String> {
  static const _kKey = 'active_tafsir_slug';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_kKey);
    if (saved == null || saved.isEmpty) {
      return TafsirEdition.muyassar.slug;
    }
    return TafsirEdition.bySlug(saved).slug;
  }

  Future<void> select(String slug) async {
    state = TafsirEdition.bySlug(slug).slug;
    await ref.read(sharedPreferencesProvider).setString(_kKey, state);
  }
}

final selectedReciterIdProvider =
    NotifierProvider<SelectedReciterNotifier, String>(
      SelectedReciterNotifier.new,
    );

final class SelectedReciterNotifier extends Notifier<String> {
  static const _kKey = 'selected_quran_reciter_id';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_kKey);
    if (saved == null || saved.isEmpty) {
      final riwayah = ref.watch(
        userPreferencesProvider.select((p) => p.audioRiwayah),
      );
      return QuranReciter.forRiwayah(riwayah).first.id;
    }
    return QuranReciter.byId(saved).id;
  }

  Future<void> select(String reciterId) async {
    state = QuranReciter.byId(reciterId).id;
    await ref.read(sharedPreferencesProvider).setString(_kKey, state);
  }
}

final tafsirStatusesProvider = FutureProvider<List<TafsirEditionStatus>>((
  ref,
) async {
  final repo = ref.watch(tafsirRepositoryProvider);
  await repo.ensureMuyassarSeeded();
  final result = await repo.getEditionStatuses();
  return result.when(
    success: (list) => list,
    failure: (failure) => throw failure,
  );
});

final verseTafsirProvider =
    FutureProvider.family<
      TafsirVerse,
      ({String editionSlug, int surahId, int ayahNumber})
    >((ref, args) async {
      final result = await ref
          .watch(tafsirRepositoryProvider)
          .getVerseTafsir(
            editionSlug: args.editionSlug,
            surahId: args.surahId,
            ayahNumber: args.ayahNumber,
          );
      return result.when(
        success: (verse) => verse,
        failure: (failure) => throw failure,
      );
    });

final downloadedSurahsProvider = FutureProvider<List<DownloadedSurahAudio>>((
  ref,
) async {
  final result = await ref.watch(audioDownloadManagerProvider).listDownloads();
  return result.when(
    success: (items) => items,
    failure: (failure) => throw failure,
  );
});

/// Download progress controller supporting cancellation for both Tafsirs and Surahs.
@immutable
final class DownloadsState {
  const DownloadsState({
    this.tafsirProgress = const <String, double>{},
    this.surahProgress = const <String, double>{},
    this.errorMessage,
  });

  final Map<String, double> tafsirProgress;
  final Map<String, double> surahProgress;
  final String? errorMessage;

  DownloadsState copyWith({
    Map<String, double>? tafsirProgress,
    Map<String, double>? surahProgress,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadsState(
      tafsirProgress: tafsirProgress ?? this.tafsirProgress,
      surahProgress: surahProgress ?? this.surahProgress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class DownloadsController extends Notifier<DownloadsState> {
  final Map<String, CancelToken> _tafsirTokens = {};
  final Map<String, CancelToken> _surahTokens = {};

  @override
  DownloadsState build() {
    ref.onDispose(() {
      for (final token in _tafsirTokens.values) {
        token.cancel('disposed');
      }
      for (final token in _surahTokens.values) {
        token.cancel('disposed');
      }
      _tafsirTokens.clear();
      _surahTokens.clear();
    });
    return const DownloadsState();
  }

  Future<Failure?> downloadTafsir(TafsirEdition edition) async {
    if (_tafsirTokens.containsKey(edition.slug)) {
      return null;
    }
    final token = CancelToken();
    _tafsirTokens[edition.slug] = token;
    state = state.copyWith(
      tafsirProgress: {...state.tafsirProgress, edition.slug: 0.0},
      clearError: true,
    );

    final result = await ref
        .read(tafsirRepositoryProvider)
        .downloadEdition(
          edition: edition,
          cancelToken: token,
          onProgress: (progress, _) {
            if (!ref.mounted) {
              return;
            }
            state = state.copyWith(
              tafsirProgress: {...state.tafsirProgress, edition.slug: progress},
            );
          },
        );

    _tafsirTokens.remove(edition.slug);
    if (!ref.mounted) {
      return result.failureOrNull;
    }

    final nextMap = Map<String, double>.from(state.tafsirProgress)
      ..remove(edition.slug);
    state = state.copyWith(
      tafsirProgress: nextMap,
      errorMessage: result.failureOrNull?.message,
    );
    ref.invalidate(tafsirStatusesProvider);
    return result.failureOrNull;
  }

  void cancelTafsir(String slug) {
    _tafsirTokens.remove(slug)?.cancel('user_cancelled');
    final nextMap = Map<String, double>.from(state.tafsirProgress)
      ..remove(slug);
    state = state.copyWith(tafsirProgress: nextMap);
  }

  Future<Failure?> deleteTafsir(String slug) async {
    final result = await ref.read(tafsirRepositoryProvider).deleteEdition(slug);
    if (ref.mounted) {
      if (ref.read(activeTafsirSlugProvider) == slug) {
        await ref
            .read(activeTafsirSlugProvider.notifier)
            .select(TafsirEdition.muyassar.slug);
      }
      ref.invalidate(tafsirStatusesProvider);
    }
    return result.failureOrNull;
  }

  String _surahKey(String reciterId, int surahId) => '$reciterId:$surahId';

  Future<Failure?> downloadSurah(QuranReciter reciter, int surahId) async {
    final key = _surahKey(reciter.id, surahId);
    if (_surahTokens.containsKey(key)) {
      return null;
    }
    final token = CancelToken();
    _surahTokens[key] = token;
    state = state.copyWith(
      surahProgress: {...state.surahProgress, key: 0.0},
      clearError: true,
    );

    final result = await ref
        .read(audioDownloadManagerProvider)
        .downloadSurah(
          reciter: reciter,
          surahId: surahId,
          cancelToken: token,
          onProgress: (progress) {
            if (!ref.mounted) {
              return;
            }
            state = state.copyWith(
              surahProgress: {...state.surahProgress, key: progress},
            );
          },
        );

    _surahTokens.remove(key);
    if (!ref.mounted) {
      return result.failureOrNull;
    }
    final nextMap = Map<String, double>.from(state.surahProgress)..remove(key);
    state = state.copyWith(
      surahProgress: nextMap,
      errorMessage: result.failureOrNull?.message,
    );
    ref.invalidate(downloadedSurahsProvider);
    return result.failureOrNull;
  }

  void cancelSurah(String reciterId, int surahId) {
    final key = _surahKey(reciterId, surahId);
    _surahTokens.remove(key)?.cancel('user_cancelled');
    final nextMap = Map<String, double>.from(state.surahProgress)..remove(key);
    state = state.copyWith(surahProgress: nextMap);
  }

  Future<Failure?> deleteSurah(String reciterId, int surahId) async {
    final result = await ref
        .read(audioDownloadManagerProvider)
        .deleteSurah(reciterId, surahId);
    if (ref.mounted) {
      ref.invalidate(downloadedSurahsProvider);
    }
    return result.failureOrNull;
  }

  Future<Failure?> deleteReciter(String reciterId) async {
    final result = await ref
        .read(audioDownloadManagerProvider)
        .deleteReciter(reciterId);
    if (ref.mounted) {
      ref.invalidate(downloadedSurahsProvider);
    }
    return result.failureOrNull;
  }
}

final downloadsControllerProvider =
    NotifierProvider<DownloadsController, DownloadsState>(
      DownloadsController.new,
    );
