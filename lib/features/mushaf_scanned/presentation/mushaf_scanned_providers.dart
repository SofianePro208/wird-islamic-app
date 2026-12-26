import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/mushaf_page_cache_manager.dart';
import '../domain/mushaf_edition_entities.dart';

final mushafPageCacheManagerProvider = Provider<MushafPageCacheManager>((ref) {
  return MushafPageCacheManager(dioClient: ref.watch(dioClientProvider));
});

/// Persists scanned Mushaf reader preferences inside `SharedPreferences`
/// so Backup & Restore captures them automatically.
class MushafScannedPrefsNotifier extends Notifier<MushafScannedPreferences> {
  @override
  MushafScannedPreferences build() {
    final raw = ref
        .watch(sharedPreferencesProvider)
        .getString(MushafScannedPreferences.storageKey);
    if (raw == null || raw.isEmpty) {
      return const MushafScannedPreferences();
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return MushafScannedPreferences.fromJson(decoded);
    } on Object {
      return const MushafScannedPreferences();
    }
  }

  Future<void> _save(MushafScannedPreferences next) async {
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        .setString(MushafScannedPreferences.storageKey, next.toJsonString());
  }

  Future<void> selectEdition(String editionId) =>
      _save(state.copyWith(selectedEditionId: editionId));

  Future<void> setPaperFilter(MushafPaperFilter filter) =>
      _save(state.copyWith(paperFilter: filter));

  Future<void> setSpreadMode(MushafSpreadMode mode) =>
      _save(state.copyWith(spreadMode: mode));

  Future<void> setBrightness(double brightness) =>
      _save(state.copyWith(brightness: brightness.clamp(0.35, 1.0)));

  Future<void> setShowAyahMarkers({required bool show}) =>
      _save(state.copyWith(showAyahMarkers: show));
}

final mushafScannedPrefsProvider =
    NotifierProvider<MushafScannedPrefsNotifier, MushafScannedPreferences>(
      MushafScannedPrefsNotifier.new,
    );

final mushafPageFileProvider = FutureProvider.autoDispose
    .family<File, ({String editionId, int page})>((ref, args) async {
      final edition = MushafEditionRegistry.byId(args.editionId);
      final manager = ref.watch(mushafPageCacheManagerProvider);
      final result = await manager.fetchPage(edition, args.page);
      return result.when(
        success: (file) {
          manager.prefetchAround(edition, args.page);
          return file;
        },
        failure: (failure) => throw failure,
      );
    });

final mushafEditionStatsProvider = FutureProvider.autoDispose
    .family<MushafEditionStats, String>((ref, editionId) {
      final edition = MushafEditionRegistry.byId(editionId);
      return ref.watch(mushafPageCacheManagerProvider).getEditionStats(edition);
    });

final mushafPageCoordsProvider = FutureProvider.autoDispose
    .family<Map<int, List<AyahPageCoord>>, String>((ref, editionId) async {
      final edition = MushafEditionRegistry.byId(editionId);
      final result = await ref
          .watch(mushafPageCacheManagerProvider)
          .loadAyahCoords(edition);
      return result.when(
        success: (map) => map,
        failure: (_) => const <int, List<AyahPageCoord>>{},
      );
    });

@immutable
final class MushafDownloadQueueState {
  const MushafDownloadQueueState({
    this.activeEditionId,
    this.isPaused = false,
    this.completedPages = 0,
    this.totalPages = 0,
    this.failedPages = 0,
    this.lastError,
  });

  final String? activeEditionId;
  final bool isPaused;
  final int completedPages;
  final int totalPages;
  final int failedPages;
  final String? lastError;

  bool get isRunning => activeEditionId != null && !isPaused;
  double get progress =>
      totalPages <= 0 ? 0.0 : (completedPages / totalPages).clamp(0.0, 1.0);
}

/// Manages parallel-bounded (`maxConcurrency = 3`), resumable, pausable, and
/// cancelable full-edition scanned Mushaf downloads.
class MushafDownloadQueueController extends Notifier<MushafDownloadQueueState> {
  static const int _maxConcurrency = 3;

  CancelToken? _cancelToken;
  bool _pauseRequested = false;
  bool _cancelRequested = false;
  int _runGeneration = 0;

  @override
  MushafDownloadQueueState build() {
    ref.onDispose(() {
      _cancelRequested = true;
      _cancelToken?.cancel();
    });
    return const MushafDownloadQueueState();
  }

  Future<void> startOrResume(MushafEdition edition) async {
    if (state.activeEditionId == edition.id && state.isRunning) {
      return;
    }
    _cancelToken?.cancel();
    final gen = ++_runGeneration;
    _pauseRequested = false;
    _cancelRequested = false;
    final token = CancelToken();
    _cancelToken = token;

    final manager = ref.read(mushafPageCacheManagerProvider);
    final missing = await manager.missingPages(edition);
    if (!ref.mounted || gen != _runGeneration) {
      return;
    }

    var completed = edition.totalPages - missing.length;
    var failed = 0;
    state = MushafDownloadQueueState(
      activeEditionId: edition.id,
      completedPages: completed,
      totalPages: edition.totalPages,
    );

    if (missing.isEmpty) {
      ref.invalidate(mushafEditionStatsProvider(edition.id));
      state = const MushafDownloadQueueState();
      return;
    }

    // Download optional ayah coordinates CSV upfront when available.
    if (edition.hasAyahCoordinates) {
      unawaited(manager.loadAyahCoords(edition));
    }

    var cursor = 0;
    Future<void> worker() async {
      while (true) {
        if (!ref.mounted ||
            gen != _runGeneration ||
            _pauseRequested ||
            _cancelRequested) {
          return;
        }
        final idx = cursor++;
        if (idx >= missing.length) {
          return;
        }
        final page = missing[idx];
        final res = await manager.fetchPage(edition, page, cancelToken: token);
        if (!ref.mounted || gen != _runGeneration) {
          return;
        }
        res.when(
          success: (_) => completed++,
          failure: (f) {
            if (!token.isCancelled) {
              failed++;
              state = MushafDownloadQueueState(
                activeEditionId: edition.id,
                isPaused: _pauseRequested,
                completedPages: completed,
                totalPages: edition.totalPages,
                failedPages: failed,
                lastError: f.message,
              );
            }
          },
        );
        if (!_pauseRequested && !_cancelRequested) {
          state = MushafDownloadQueueState(
            activeEditionId: edition.id,
            completedPages: completed,
            totalPages: edition.totalPages,
            failedPages: failed,
            lastError: state.lastError,
          );
        }
      }
    }

    await Future.wait(<Future<void>>[
      for (var i = 0; i < _maxConcurrency; i++) worker(),
    ]);

    if (!ref.mounted || gen != _runGeneration) {
      return;
    }

    ref.invalidate(mushafEditionStatsProvider(edition.id));
    if (_pauseRequested) {
      state = MushafDownloadQueueState(
        activeEditionId: edition.id,
        isPaused: true,
        completedPages: completed,
        totalPages: edition.totalPages,
        failedPages: failed,
        lastError: state.lastError,
      );
    } else {
      state = MushafDownloadQueueState(
        completedPages: completed,
        totalPages: edition.totalPages,
        failedPages: failed,
        lastError: failed > 0 ? state.lastError : null,
      );
    }
  }

  void pause() {
    if (state.activeEditionId == null) {
      return;
    }
    _pauseRequested = true;
    _cancelToken?.cancel();
    state = MushafDownloadQueueState(
      activeEditionId: state.activeEditionId,
      isPaused: true,
      completedPages: state.completedPages,
      totalPages: state.totalPages,
      failedPages: state.failedPages,
      lastError: state.lastError,
    );
  }

  void cancel() {
    _cancelRequested = true;
    _pauseRequested = false;
    _runGeneration++;
    _cancelToken?.cancel();
    final prevId = state.activeEditionId;
    state = const MushafDownloadQueueState();
    if (prevId != null) {
      ref.invalidate(mushafEditionStatsProvider(prevId));
    }
  }

  Future<void> deleteEdition(MushafEdition edition) async {
    if (state.activeEditionId == edition.id) {
      cancel();
    }
    await ref.read(mushafPageCacheManagerProvider).deleteEdition(edition);
    if (ref.mounted) {
      ref.invalidate(mushafEditionStatsProvider(edition.id));
    }
  }
}

final mushafDownloadQueueProvider =
    NotifierProvider<MushafDownloadQueueController, MushafDownloadQueueState>(
      MushafDownloadQueueController.new,
    );
