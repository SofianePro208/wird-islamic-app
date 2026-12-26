import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../data/quran_study_repository.dart';
import '../domain/quran_study_entities.dart';

final quranStudyRepositoryProvider = Provider<QuranStudyRepository>((ref) {
  return QuranStudyRepository();
});

final translationCacheManagerProvider = Provider<TranslationCacheManager>((
  ref,
) {
  return TranslationCacheManager(dioClient: ref.watch(dioClientProvider));
});

final verseGharibProvider =
    FutureProvider.family<GharibEntry?, ({int surahId, int ayahNumber})>((
      ref,
      args,
    ) async {
      return ref
          .watch(quranStudyRepositoryProvider)
          .getGharib(args.surahId, args.ayahNumber);
    });

final verseAsbabProvider =
    FutureProvider.family<AsbabNuzulEntry?, ({int surahId, int ayahNumber})>((
      ref,
      args,
    ) async {
      return ref
          .watch(quranStudyRepositoryProvider)
          .getAsbabNuzul(args.surahId, args.ayahNumber);
    });

/// Persists active translation edition (`en_sahih` or `fr_hamidullah`).
final class ActiveTranslationNotifier extends Notifier<String> {
  static const String storageKey = 'quran_active_translation_id';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(storageKey);
    if (saved == null || saved.isEmpty) {
      return TranslationEdition.englishSahih.id;
    }
    return TranslationEdition.byId(saved).id;
  }

  Future<void> select(String id) async {
    final validId = TranslationEdition.byId(id).id;
    state = validId;
    await ref.read(sharedPreferencesProvider).setString(storageKey, validId);
  }
}

final activeTranslationIdProvider =
    NotifierProvider<ActiveTranslationNotifier, String>(
      ActiveTranslationNotifier.new,
    );

/// Persists optional display of the active translation directly below ayahs.
final class ShowTranslationBelowAyahsNotifier extends Notifier<bool> {
  static const String storageKey = 'quran_show_translation_below';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

final showTranslationBelowAyahsProvider =
    NotifierProvider<ShowTranslationBelowAyahsNotifier, bool>(
      ShowTranslationBelowAyahsNotifier.new,
    );

final translationStatusesProvider =
    FutureProvider<List<TranslationEditionStatus>>((ref) async {
      return ref.watch(translationCacheManagerProvider).listStatuses();
    });

final verseTranslationProvider =
    FutureProvider.family<
      String?,
      ({String editionId, int surahId, int ayahNumber})
    >((ref, args) async {
      return ref
          .watch(translationCacheManagerProvider)
          .getVerseTranslation(
            editionId: args.editionId,
            surahId: args.surahId,
            ayahNumber: args.ayahNumber,
          );
    });

@immutable
final class TranslationDownloadState {
  const TranslationDownloadState({
    this.progress = const <String, double>{},
    this.errorMessage,
  });

  final Map<String, double> progress;
  final String? errorMessage;

  TranslationDownloadState copyWith({
    Map<String, double>? progress,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TranslationDownloadState(
      progress: progress ?? this.progress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class TranslationDownloadController
    extends Notifier<TranslationDownloadState> {
  final Map<String, CancelToken> _tokens = {};

  @override
  TranslationDownloadState build() {
    ref.onDispose(() {
      for (final t in _tokens.values) {
        t.cancel('disposed');
      }
      _tokens.clear();
    });
    return const TranslationDownloadState();
  }

  Future<Failure?> download(TranslationEdition edition) async {
    if (_tokens.containsKey(edition.id)) return null;
    final token = CancelToken();
    _tokens[edition.id] = token;
    state = state.copyWith(
      progress: {...state.progress, edition.id: 0.0},
      clearError: true,
    );
    final res = await ref
        .read(translationCacheManagerProvider)
        .downloadEdition(
          edition: edition,
          cancelToken: token,
          onProgress: (p) {
            if (!ref.mounted) return;
            state = state.copyWith(
              progress: {...state.progress, edition.id: p},
            );
          },
        );
    _tokens.remove(edition.id);
    if (!ref.mounted) return res.failureOrNull;
    final next = Map<String, double>.from(state.progress)..remove(edition.id);
    state = state.copyWith(
      progress: next,
      errorMessage: res.failureOrNull?.message,
    );
    ref.invalidate(translationStatusesProvider);
    ref.invalidate(verseTranslationProvider);
    return res.failureOrNull;
  }

  void cancel(String editionId) {
    _tokens.remove(editionId)?.cancel('user_cancelled');
    final next = Map<String, double>.from(state.progress)..remove(editionId);
    state = state.copyWith(progress: next);
  }

  Future<void> delete(String editionId) async {
    await ref.read(translationCacheManagerProvider).deleteEdition(editionId);
    if (!ref.mounted) return;
    ref.invalidate(translationStatusesProvider);
    ref.invalidate(verseTranslationProvider);
  }
}

final translationDownloadProvider =
    NotifierProvider<TranslationDownloadController, TranslationDownloadState>(
      TranslationDownloadController.new,
    );
