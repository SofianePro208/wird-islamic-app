import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failures.dart';
import '../../../core/providers/core_providers.dart';
import '../data/ruqyah_repository.dart';
import '../domain/ruqyah_entities.dart';

final ruqyahRepositoryProvider = Provider<RuqyahRepository>((ref) {
  return RuqyahRepository(dioClient: ref.watch(dioClientProvider));
});

final ruqyahItemsProvider = FutureProvider<List<RuqyahItem>>((ref) {
  return ref.watch(ruqyahRepositoryProvider).loadItems();
});

@immutable
final class RuqyahDownloadsState {
  const RuqyahDownloadsState({
    this.downloadedIds = const <String>{},
    this.progressById = const <String, double>{},
  });

  final Set<String> downloadedIds;
  final Map<String, double> progressById;

  RuqyahDownloadsState copyWith({
    Set<String>? downloadedIds,
    Map<String, double>? progressById,
  }) {
    return RuqyahDownloadsState(
      downloadedIds: downloadedIds ?? this.downloadedIds,
      progressById: progressById ?? this.progressById,
    );
  }
}

final class RuqyahDownloadsController extends Notifier<RuqyahDownloadsState> {
  final Map<String, CancelToken> _cancelTokens = <String, CancelToken>{};

  @override
  RuqyahDownloadsState build() {
    ref.onDispose(() {
      for (final token in _cancelTokens.values) {
        if (!token.isCancelled) {
          token.cancel();
        }
      }
      _cancelTokens.clear();
    });
    Future<void>.microtask(_refreshDownloaded);
    return const RuqyahDownloadsState();
  }

  Future<void> _refreshDownloaded() async {
    final ids = await ref
        .read(ruqyahRepositoryProvider)
        .listDownloadedTrackIds();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(downloadedIds: ids);
  }

  Future<Failure?> download(RuqyahAudioTrack track) async {
    if (_cancelTokens.containsKey(track.id)) {
      return null;
    }
    final token = CancelToken();
    _cancelTokens[track.id] = token;
    final nextProgress = Map<String, double>.from(state.progressById)
      ..[track.id] = 0.0;
    state = state.copyWith(progressById: nextProgress);

    final result = await ref
        .read(ruqyahRepositoryProvider)
        .downloadTrack(
          track: track,
          cancelToken: token,
          onProgress: (p) {
            if (!ref.mounted) {
              return;
            }
            final updated = Map<String, double>.from(state.progressById)
              ..[track.id] = p;
            state = state.copyWith(progressById: updated);
          },
        );

    _cancelTokens.remove(track.id);
    if (!ref.mounted) {
      return result.failureOrNull;
    }
    final cleared = Map<String, double>.from(state.progressById)
      ..remove(track.id);
    state = state.copyWith(progressById: cleared);
    await _refreshDownloaded();
    return result.failureOrNull;
  }

  void cancel(String trackId) {
    final token = _cancelTokens.remove(trackId);
    if (token != null && !token.isCancelled) {
      token.cancel();
    }
    final cleared = Map<String, double>.from(state.progressById)
      ..remove(trackId);
    state = state.copyWith(progressById: cleared);
  }

  Future<void> delete(String trackId) async {
    await ref.read(ruqyahRepositoryProvider).deleteTrack(trackId);
    await _refreshDownloaded();
  }
}

final ruqyahDownloadsProvider =
    NotifierProvider<RuqyahDownloadsController, RuqyahDownloadsState>(
      RuqyahDownloadsController.new,
    );
