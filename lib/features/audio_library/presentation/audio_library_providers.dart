import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../quran/domain/audio_entities.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../data/audio_library_repository.dart';
import '../data/reciter_portrait_cache.dart';
import '../domain/audio_library_entities.dart';

final reciterPortraitCacheProvider = Provider<ReciterPortraitCache>((ref) {
  return ReciterPortraitCache(dioClient: ref.watch(dioClientProvider));
});

final audioLibraryRepositoryProvider = Provider<AudioLibraryRepository>((ref) {
  return AudioLibraryRepository(ref.watch(sharedPreferencesProvider));
});

@immutable
final class AudioLibraryState {
  const AudioLibraryState({
    this.favoriteReciterIds = const <String>{},
    this.playlists = AudioPlaylist.defaults,
    this.resumePositions = const <String, ResumePosition>{},
  });

  final Set<String> favoriteReciterIds;
  final List<AudioPlaylist> playlists;
  final Map<String, ResumePosition> resumePositions;

  ResumePosition? resumeFor(String reciterId, int surahId) =>
      resumePositions['$reciterId:$surahId'];

  AudioPlaylist? playlistById(String id) {
    for (final pl in playlists) {
      if (pl.id == id) {
        return pl;
      }
    }
    return null;
  }

  bool isTrackInPlaylist(String playlistId, String reciterId, int surahId) {
    final pl = playlistById(playlistId);
    if (pl == null) {
      return false;
    }
    return pl.tracks.any(
      (t) => t.reciterId == reciterId && t.surahId == surahId,
    );
  }

  AudioLibraryState copyWith({
    Set<String>? favoriteReciterIds,
    List<AudioPlaylist>? playlists,
    Map<String, ResumePosition>? resumePositions,
  }) {
    return AudioLibraryState(
      favoriteReciterIds: favoriteReciterIds ?? this.favoriteReciterIds,
      playlists: playlists ?? this.playlists,
      resumePositions: resumePositions ?? this.resumePositions,
    );
  }
}

/// Manages favorite reciters, custom MP3 playlists, and per-surah resume playback.
final class AudioLibraryController extends Notifier<AudioLibraryState> {
  @override
  AudioLibraryState build() {
    final repo = ref.watch(audioLibraryRepositoryProvider);
    return AudioLibraryState(
      favoriteReciterIds: repo.loadFavoriteReciters(),
      playlists: repo.loadPlaylists(),
      resumePositions: repo.loadResumePositions(),
    );
  }

  Future<void> toggleFavoriteReciter(String reciterId) async {
    final next = Set<String>.from(state.favoriteReciterIds);
    if (!next.add(reciterId)) {
      next.remove(reciterId);
    }
    await ref.read(audioLibraryRepositoryProvider).saveFavoriteReciters(next);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(favoriteReciterIds: Set<String>.unmodifiable(next));
  }

  Future<AudioPlaylist?> createPlaylist(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) {
      return null;
    }
    final playlist = AudioPlaylist(
      id: 'pl_${DateTime.now().microsecondsSinceEpoch}',
      nameAr: name,
    );
    final updated = List<AudioPlaylist>.unmodifiable([
      ...state.playlists,
      playlist,
    ]);
    await ref.read(audioLibraryRepositoryProvider).savePlaylists(updated);
    if (!ref.mounted) {
      return null;
    }
    state = state.copyWith(playlists: updated);
    return playlist;
  }

  Future<void> renamePlaylist(String playlistId, String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) {
      return;
    }
    final updated = state.playlists
        .map(
          (pl) => pl.id == playlistId && !pl.isSystem
              ? pl.copyWith(nameAr: name)
              : pl,
        )
        .toList(growable: false);
    await ref.read(audioLibraryRepositoryProvider).savePlaylists(updated);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(playlists: updated);
  }

  Future<void> deletePlaylist(String playlistId) async {
    final updated = state.playlists
        .where((pl) => pl.id != playlistId || pl.isSystem)
        .toList(growable: false);
    await ref.read(audioLibraryRepositoryProvider).savePlaylists(updated);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(playlists: updated);
  }

  Future<bool> toggleTrackInPlaylist({
    required String playlistId,
    required AudioTrackRef track,
  }) async {
    var added = false;
    final updated = state.playlists
        .map((pl) {
          if (pl.id != playlistId) {
            return pl;
          }
          final exists = pl.tracks.contains(track);
          final nextTracks = exists
              ? pl.tracks.where((t) => t != track).toList(growable: false)
              : <AudioTrackRef>[...pl.tracks, track];
          added = !exists;
          return pl.copyWith(tracks: nextTracks);
        })
        .toList(growable: false);
    await ref.read(audioLibraryRepositoryProvider).savePlaylists(updated);
    if (!ref.mounted) {
      return false;
    }
    state = state.copyWith(playlists: updated);
    return added;
  }

  Future<void> saveResumePosition({
    required String reciterId,
    required int surahId,
    required Duration position,
    required Duration duration,
  }) async {
    final key = '$reciterId:$surahId';
    final nextMap = Map<String, ResumePosition>.from(state.resumePositions);

    // Clear when near the end or reset below 2 seconds so completed surahs start fresh.
    final nearEnd =
        duration.inMilliseconds > 5000 &&
        position.inMilliseconds >= duration.inMilliseconds - 3000;
    if (position.inMilliseconds < 2000 || nearEnd) {
      if (!nextMap.containsKey(key)) {
        return;
      }
      nextMap.remove(key);
    } else {
      nextMap[key] = ResumePosition(
        reciterId: reciterId,
        surahId: surahId,
        positionMs: position.inMilliseconds,
        durationMs: duration.inMilliseconds,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      // Keep the resume history bounded to the 100 most recent surahs.
      if (nextMap.length > 100) {
        final entries = nextMap.entries.toList()
          ..sort((a, b) => a.value.updatedAtMs.compareTo(b.value.updatedAtMs));
        nextMap.remove(entries.first.key);
      }
    }

    await ref.read(audioLibraryRepositoryProvider).saveResumePositions(nextMap);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      resumePositions: Map<String, ResumePosition>.unmodifiable(nextMap),
    );
  }
}

final audioLibraryProvider =
    NotifierProvider<AudioLibraryController, AudioLibraryState>(
      AudioLibraryController.new,
    );

/// Sequential MP3 download queue supporting single, batch, and full-Mushaf
/// downloads with pause, resume, cancel, and atomic `.part` file protection.
final class Mp3DownloadQueueController extends Notifier<Mp3QueueState> {
  CancelToken? _activeToken;
  String? _activeKey;
  bool _loopRunning = false;

  @override
  Mp3QueueState build() {
    ref.onDispose(() {
      _activeToken?.cancel('disposed');
      _activeToken = null;
      _activeKey = null;
    });
    return const Mp3QueueState();
  }

  void enqueueSurahs({
    required QuranReciter reciter,
    required List<({int id, String nameAr})> surahs,
  }) {
    final existingKeys = state.items
        .where(
          (i) =>
              i.status == Mp3QueueItemStatus.queued ||
              i.status == Mp3QueueItemStatus.downloading ||
              i.status == Mp3QueueItemStatus.paused,
        )
        .map((i) => i.key)
        .toSet();

    final added = <Mp3QueueItem>[];
    for (final s in surahs) {
      if (!reciter.hasSurah(s.id)) {
        continue;
      }
      final key = '${reciter.id}:${s.id}';
      if (existingKeys.contains(key)) {
        continue;
      }
      added.add(
        Mp3QueueItem(
          reciterId: reciter.id,
          surahId: s.id,
          surahNameAr: s.nameAr,
          status: state.isPaused
              ? Mp3QueueItemStatus.paused
              : Mp3QueueItemStatus.queued,
        ),
      );
    }

    if (added.isEmpty) {
      return;
    }

    final retained = state.items
        .where((i) => i.status != Mp3QueueItemStatus.cancelled)
        .toList();
    state = state.copyWith(items: [...retained, ...added]);
    if (!state.isPaused) {
      unawaited(_pumpQueue());
    }
  }

  void pauseQueue() {
    state = state.copyWith(
      isPaused: true,
      items: state.items
          .map(
            (item) =>
                item.status == Mp3QueueItemStatus.queued ||
                    item.status == Mp3QueueItemStatus.downloading
                ? item.copyWith(status: Mp3QueueItemStatus.paused)
                : item,
          )
          .toList(growable: false),
    );
    _activeToken?.cancel('paused');
    _activeToken = null;
    _activeKey = null;
  }

  void resumeQueue() {
    state = state.copyWith(
      isPaused: false,
      items: state.items
          .map(
            (item) =>
                item.status == Mp3QueueItemStatus.paused ||
                    item.status == Mp3QueueItemStatus.failed
                ? item.copyWith(
                    status: Mp3QueueItemStatus.queued,
                    clearError: true,
                  )
                : item,
          )
          .toList(growable: false),
    );
    unawaited(_pumpQueue());
  }

  void cancelItem(String reciterId, int surahId) {
    final key = '$reciterId:$surahId';
    if (_activeKey == key) {
      _activeToken?.cancel('cancelled');
      _activeToken = null;
      _activeKey = null;
    }
    state = state.copyWith(
      items: state.items
          .map(
            (item) => item.key == key
                ? item.copyWith(status: Mp3QueueItemStatus.cancelled)
                : item,
          )
          .toList(growable: false),
    );
  }

  void cancelAllAndClear() {
    _activeToken?.cancel('cancelled_all');
    _activeToken = null;
    _activeKey = null;
    state = const Mp3QueueState();
  }

  void clearFinished() {
    state = state.copyWith(
      items: state.items
          .where(
            (i) =>
                i.status != Mp3QueueItemStatus.completed &&
                i.status != Mp3QueueItemStatus.cancelled,
          )
          .toList(growable: false),
    );
  }

  Future<void> _pumpQueue() async {
    if (_loopRunning || !ref.mounted) {
      return;
    }
    _loopRunning = true;
    state = state.copyWith(isProcessing: true);

    try {
      while (ref.mounted && !state.isPaused) {
        final nextIndex = state.items.indexWhere(
          (item) => item.status == Mp3QueueItemStatus.queued,
        );
        if (nextIndex == -1) {
          break;
        }
        final item = state.items[nextIndex];
        final reciter = QuranReciter.byId(item.reciterId);
        final token = CancelToken();
        _activeToken = token;
        _activeKey = item.key;

        _replaceItem(
          item.key,
          item.copyWith(
            status: Mp3QueueItemStatus.downloading,
            clearError: true,
          ),
        );

        final result = await ref
            .read(audioDownloadManagerProvider)
            .downloadSurah(
              reciter: reciter,
              surahId: item.surahId,
              cancelToken: token,
              onProgress: (progress) {
                if (!ref.mounted || token.isCancelled) {
                  return;
                }
                final current = state.itemFor(item.reciterId, item.surahId);
                if (current != null &&
                    current.status == Mp3QueueItemStatus.downloading) {
                  _replaceItem(item.key, current.copyWith(progress: progress));
                }
              },
            );

        if (!ref.mounted) {
          break;
        }

        if (_activeKey == item.key) {
          _activeToken = null;
          _activeKey = null;
        }

        final latest = state.itemFor(item.reciterId, item.surahId);
        if (latest == null) {
          continue;
        }
        if (latest.status == Mp3QueueItemStatus.cancelled ||
            latest.status == Mp3QueueItemStatus.paused) {
          continue;
        }

        result.when(
          success: (_) {
            _replaceItem(
              item.key,
              latest.copyWith(
                status: Mp3QueueItemStatus.completed,
                progress: 1.0,
                clearError: true,
              ),
            );
            ref.invalidate(downloadedSurahsProvider);
          },
          failure: (failure) {
            if (token.isCancelled) {
              return;
            }
            _replaceItem(
              item.key,
              latest.copyWith(
                status: Mp3QueueItemStatus.failed,
                errorMessage: failure.message,
              ),
            );
          },
        );
      }
    } finally {
      _loopRunning = false;
      if (ref.mounted) {
        state = state.copyWith(isProcessing: false);
      }
    }
  }

  void _replaceItem(String key, Mp3QueueItem updated) {
    state = state.copyWith(
      items: state.items
          .map((item) => item.key == key ? updated : item)
          .toList(growable: false),
    );
  }
}

final mp3DownloadQueueProvider =
    NotifierProvider<Mp3DownloadQueueController, Mp3QueueState>(
      Mp3DownloadQueueController.new,
    );
