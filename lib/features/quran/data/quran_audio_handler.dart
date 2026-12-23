import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../domain/audio_entities.dart';
import 'audio_download_manager.dart';

/// Background-capable Quran audio handler integrating `audio_service`,
/// `just_audio`, and explicit `audio_session` Audio Focus management.
///
/// Always cancels every [StreamSubscription] and disposes [AudioPlayer] in
/// [dispose] to guarantee zero memory leaks.
class QuranAudioHandler extends BaseAudioHandler with SeekHandler {
  QuranAudioHandler({required this._downloadManager, AudioPlayer? player})
    : _player = player ?? AudioPlayer() {
    _subscriptions.add(
      _player.playbackEventStream.listen(_broadcastPlaybackState),
    );
    _subscriptions.add(
      _player.positionStream.listen((position) {
        _emit(_snapshot.copyWith(position: position));
      }),
    );
    _subscriptions.add(
      _player.durationStream.listen((duration) {
        if (duration != null) {
          _emit(_snapshot.copyWith(duration: duration));
        }
      }),
    );
    _subscriptions.add(
      _player.playingStream.listen((playing) {
        _emit(_snapshot.copyWith(isPlaying: playing));
      }),
    );
    _subscriptions.add(
      _player.processingStateStream.listen((state) {
        final buffering =
            state == ProcessingState.loading ||
            state == ProcessingState.buffering;
        _emit(_snapshot.copyWith(isBuffering: buffering));
        if (state == ProcessingState.completed) {
          unawaited(_handlePlaybackCompleted());
        }
      }),
    );
    _subscriptions.add(
      _player.currentIndexStream.listen((index) {
        if (index == null || !_snapshot.isAyahByAyah) {
          return;
        }
        final ayah = index + 1;
        if (_snapshot.repeatMode == AudioRepeatMode.range &&
            ayah > _snapshot.rangeEndAyah) {
          unawaited(seekToAyah(_snapshot.rangeStartAyah));
          return;
        }
        _emit(_snapshot.copyWith(ayahNumber: ayah));
        _updateMediaItem();
      }),
    );
  }

  final AudioDownloadManager _downloadManager;
  final AudioPlayer _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final StreamController<QuranAudioSnapshot> _snapshotController =
      StreamController<QuranAudioSnapshot>.broadcast();

  QuranAudioSnapshot _snapshot = const QuranAudioSnapshot();
  bool _audioSessionConfigured = false;
  bool _wasPlayingBeforeInterruption = false;
  bool _disposed = false;
  Timer? _sleepTimer;
  DateTime? _sleepDeadline;

  static const Duration _fadeOutWindow = Duration(seconds: 5);
  static const List<int> supportedSleepMinutes = [5, 10, 15, 30, 45, 60];

  QuranAudioSnapshot get snapshot => _snapshot;
  Stream<QuranAudioSnapshot> get snapshotStream => _snapshotController.stream;

  void _emit(QuranAudioSnapshot next) {
    _snapshot = next;
    if (!_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }

  Future<void> _ensureAudioSession() async {
    if (_audioSessionConfigured) {
      return;
    }
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      _subscriptions.add(
        session.interruptionEventStream.listen((event) {
          if (event.begin) {
            switch (event.type) {
              case AudioInterruptionType.duck:
                unawaited(_player.setVolume(0.35));
              case AudioInterruptionType.pause:
              case AudioInterruptionType.unknown:
                _wasPlayingBeforeInterruption = _player.playing;
                unawaited(pause());
            }
          } else {
            switch (event.type) {
              case AudioInterruptionType.duck:
                unawaited(_player.setVolume(1.0));
              case AudioInterruptionType.pause:
                if (_wasPlayingBeforeInterruption) {
                  _wasPlayingBeforeInterruption = false;
                  unawaited(play());
                }
              case AudioInterruptionType.unknown:
                _wasPlayingBeforeInterruption = false;
            }
          }
        }),
      );
      _subscriptions.add(
        session.becomingNoisyEventStream.listen((_) {
          unawaited(pause());
        }),
      );
      _audioSessionConfigured = true;
    } on Object {
      // Keep false so future playback attempts can retry configuring AudioSession.
      _audioSessionConfigured = false;
    }
  }

  /// Starts playing a surah (prefers offline downloaded MP3 if available,
  /// otherwise ayah-by-ayah for Hafs or full-surah stream for Warsh).
  Future<void> playSurah({
    required QuranReciter reciter,
    required int surahId,
    required String surahNameAr,
    required int totalAyahs,
    int startAyah = 1,
    bool forceFullSurah = false,
  }) async {
    await _ensureAudioSession();
    final safeStart = startAyah.clamp(1, totalAyahs);

    try {
      final localFile = await _downloadManager.getLocalSurahFile(
        reciter.id,
        surahId,
      );

      final useOffline = localFile != null;
      final useAyahByAyah =
          !useOffline && !forceFullSurah && reciter.supportsAyahByAyah;

      _emit(
        _snapshot.copyWith(
          isActive: true,
          isBuffering: true,
          isAyahByAyah: useAyahByAyah,
          isPlayingOffline: useOffline,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: safeStart,
          totalAyahs: totalAyahs,
          position: Duration.zero,
          duration: Duration.zero,
          rangeStartAyah: safeStart,
          rangeEndAyah: totalAyahs,
          clearError: true,
        ),
      );
      _updateMediaItem();

      if (useOffline) {
        await _player.setAudioSource(AudioSource.file(localFile.path));
      } else if (useAyahByAyah) {
        final sources = <AudioSource>[
          for (var ayah = 1; ayah <= totalAyahs; ayah++)
            AudioSource.uri(Uri.parse(reciter.ayahUrl(surahId, ayah)!)),
        ];
        await _player.setAudioSources(
          sources,
          initialIndex: safeStart - 1,
          initialPosition: Duration.zero,
        );
      } else {
        await _player.setAudioSource(
          AudioSource.uri(Uri.parse(reciter.surahUrl(surahId))),
        );
      }

      await _applyLoopMode(_snapshot.repeatMode);
      await _player.setSpeed(_snapshot.speed);
      await _player.play();
    } on Object {
      _emit(
        _snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          errorMessage: 'تعذّر تشغيل التلاوة. تحقّق من اتصال الإنترنت أو حمّل السورة للاستماع بدون إنترنت.',
        ),
      );
    }
  }

  Future<void> _handlePlaybackCompleted() async {
    if (_snapshot.stopAtEndOfSurah) {
      cancelSleepTimer();
      await _player.setVolume(1.0);
      await pause();
      return;
    }
    if (_snapshot.repeatMode == AudioRepeatMode.range &&
        _snapshot.isAyahByAyah) {
      await seekToAyah(_snapshot.rangeStartAyah);
      await play();
    } else if (_snapshot.repeatMode == AudioRepeatMode.surah) {
      await seek(Duration.zero);
      if (_snapshot.isAyahByAyah) {
        await seekToAyah(1);
      }
      await play();
    }
  }

  Future<void> _applyLoopMode(AudioRepeatMode mode) async {
    if (_snapshot.stopAtEndOfSurah) {
      await _player.setLoopMode(LoopMode.off);
      return;
    }
    final loop = switch (mode) {
      AudioRepeatMode.off => LoopMode.off,
      AudioRepeatMode.ayah =>
        _snapshot.isAyahByAyah ? LoopMode.one : LoopMode.off,
      AudioRepeatMode.range => LoopMode.off,
      AudioRepeatMode.surah => LoopMode.all,
    };
    await _player.setLoopMode(loop);
  }

  /// Starts a countdown sleep timer that smoothly fades out audio over the
  /// final 5 seconds, pauses playback, and restores volume to `1.0`.
  void startSleepTimer(Duration duration) {
    cancelSleepTimer();
    if (duration <= Duration.zero) {
      return;
    }
    _sleepDeadline = DateTime.now().add(duration);
    _emit(
      _snapshot.copyWith(
        sleepTimerRemaining: duration,
        stopAtEndOfSurah: false,
      ),
    );
    unawaited(_applyLoopMode(_snapshot.repeatMode));

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final deadline = _sleepDeadline;
      if (_disposed || deadline == null) {
        timer.cancel();
        return;
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        unawaited(_finishSleepTimer());
        return;
      }
      if (remaining <= _fadeOutWindow) {
        final fraction =
            (remaining.inMilliseconds / _fadeOutWindow.inMilliseconds).clamp(
              0.1,
              1.0,
            );
        unawaited(_player.setVolume(fraction));
      }
      _emit(_snapshot.copyWith(sleepTimerRemaining: remaining));
    });
  }

  /// Configures recitation to pause automatically when the current surah ends.
  Future<void> setSleepAtEndOfSurah({required bool enabled}) async {
    cancelSleepTimer();
    _emit(_snapshot.copyWith(stopAtEndOfSurah: enabled, clearSleepTimer: true));
    await _applyLoopMode(_snapshot.repeatMode);
  }

  /// Cancels any active sleep timer and restores full playback volume safely.
  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepDeadline = null;
    if (_snapshot.hasActiveSleepTimer) {
      _emit(_snapshot.copyWith(clearSleepTimer: true, stopAtEndOfSurah: false));
      unawaited(_player.setVolume(1.0));
      unawaited(_applyLoopMode(_snapshot.repeatMode));
    }
  }

  Future<void> _finishSleepTimer() async {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepDeadline = null;
    _emit(_snapshot.copyWith(clearSleepTimer: true, stopAtEndOfSurah: false));
    await pause();
    await _player.setVolume(1.0);
    await _applyLoopMode(_snapshot.repeatMode);
  }

  Future<void> setQuranRepeatMode(AudioRepeatMode mode) async {
    _emit(_snapshot.copyWith(repeatMode: mode));
    await _applyLoopMode(mode);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final mapped = switch (repeatMode) {
      AudioServiceRepeatMode.none => AudioRepeatMode.off,
      AudioServiceRepeatMode.one => AudioRepeatMode.ayah,
      AudioServiceRepeatMode.all ||
      AudioServiceRepeatMode.group => AudioRepeatMode.surah,
    };
    await setQuranRepeatMode(mapped);
  }

  Future<void> setAyahRange({
    required int startAyah,
    required int endAyah,
  }) async {
    final safeStart = startAyah.clamp(1, _snapshot.totalAyahs);
    final safeEnd = endAyah.clamp(safeStart, _snapshot.totalAyahs);
    _emit(
      _snapshot.copyWith(
        rangeStartAyah: safeStart,
        rangeEndAyah: safeEnd,
        repeatMode: AudioRepeatMode.range,
      ),
    );
    await _applyLoopMode(AudioRepeatMode.range);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final safeSpeed = speed.clamp(0.5, 2.0);
    _emit(_snapshot.copyWith(speed: safeSpeed));
    await _player.setSpeed(safeSpeed);
  }

  Future<void> seekToAyah(int ayahNumber) async {
    if (!_snapshot.isAyahByAyah) {
      return;
    }
    final target = ayahNumber.clamp(1, _snapshot.totalAyahs);
    await _player.seek(Duration.zero, index: target - 1);
    _emit(_snapshot.copyWith(ayahNumber: target, position: Duration.zero));
    _updateMediaItem();
  }

  @override
  Future<void> play() async {
    await _ensureAudioSession();
    _emit(_snapshot.copyWith(clearError: true));
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    cancelSleepTimer();
    await _player.setVolume(1.0);
    await _player.stop();
    _emit(_snapshot.copyWith(isActive: false, isPlaying: false));
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_snapshot.isAyahByAyah && _player.hasNext) {
      await _player.seekToNext();
    } else if (_snapshot.isAyahByAyah &&
        _snapshot.ayahNumber < _snapshot.totalAyahs) {
      await seekToAyah(_snapshot.ayahNumber + 1);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.isAyahByAyah && _player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (_snapshot.isAyahByAyah && _snapshot.ayahNumber > 1) {
      await seekToAyah(_snapshot.ayahNumber - 1);
    } else {
      await _player.seek(Duration.zero);
    }
  }

  void _updateMediaItem() {
    final subtitle = _snapshot.isAyahByAyah
        ? '${_snapshot.reciter.nameAr} • آية ${_snapshot.ayahNumber}'
        : _snapshot.reciter.nameAr;
    mediaItem.add(
      MediaItem(
        id: '${_snapshot.reciter.id}:${_snapshot.surahId}:${_snapshot.ayahNumber}',
        album: 'وِرد — القرآن الكريم',
        title: 'سورة ${_snapshot.surahNameAr}',
        artist: subtitle,
        duration: _player.duration,
      ),
    );
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    final processingState = switch (_player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (_snapshot.isAyahByAyah) MediaControl.skipToPrevious,
          if (_player.playing) MediaControl.pause else MediaControl.play,
          if (_snapshot.isAyahByAyah) MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: _snapshot.isAyahByAyah
            ? const [0, 1, 2]
            : const [0, 1],
        processingState: processingState,
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }

  /// Releases all stream subscriptions, timers, controllers, and the player.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepDeadline = null;
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _snapshotController.close();
    await _player.dispose();
  }
}
