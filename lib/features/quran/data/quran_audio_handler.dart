import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../../live_radio/domain/radio_entities.dart';
import '../domain/audio_entities.dart';
import '../domain/quran_entities.dart';
import 'android_auto_media_tree.dart';
import 'audio_download_manager.dart';
import 'ayah_audio_cache_manager.dart';
import 'ayat_timing_repository.dart';

/// Background-capable Quran audio handler integrating `audio_service`,
/// `just_audio`, and explicit `audio_session` Audio Focus management.
///
/// Implements the 3-tier hybrid ayah engine:
/// 1. Direct Verse-by-Verse (`EveryAyah`, cached atomically per ayah).
/// 2. MP3Quran Ayat Timing v3 exact millisecond seek + live tracking.
/// 3. Safe Full-Surah fallback with clear status metadata.
///
/// Always cancels every [StreamSubscription] and disposes [AudioPlayer] in
/// [dispose] to guarantee zero memory leaks.
class QuranAudioHandler extends BaseAudioHandler with SeekHandler {
  QuranAudioHandler({
    required this._downloadManager,
    this._timingRepository,
    this._ayahCacheManager,
    AudioPlayer? player,
    this.portraitFileResolver,
    this.onPositionSaved,
    this.mediaTreeBuilder,
  }) : _player = player ?? AudioPlayer() {
    _subscriptions.add(
      _player.playbackEventStream.listen(
        _broadcastPlaybackState,
        onError: (Object error, StackTrace stackTrace) {
          if (_snapshot.isLiveStream && !_userPausedOrStopped) {
            _scheduleLiveReconnect();
          } else if (_snapshot.isActive && !_disposed) {
            _emit(
              _snapshot.copyWith(
                isBuffering: false,
                isPlaying: false,
                errorMessage:
                    'تعذّر إكمال التشغيل الصوتي. تحقّق من الاتصال بالإنترنت.',
              ),
            );
          }
        },
      ),
    );
    _subscriptions.add(
      _player.positionStream.listen((position) {
        if (!_snapshot.isLiveStream) {
          _emit(_snapshot.copyWith(position: position));
          _handleTimingPosition(position);
          _maybeSaveResumePosition(position);
        }
      }),
    );
    _subscriptions.add(
      _player.durationStream.listen((duration) {
        if (duration != null && !_snapshot.isLiveStream) {
          _emit(_snapshot.copyWith(duration: duration));
        }
      }),
    );
    _subscriptions.add(
      _player.playingStream.listen((playing) {
        if (_snapshot.isLiveStream) {
          if (playing && _player.processingState == ProcessingState.ready) {
            _reconnectAttempts = 0;
            _emit(
              _snapshot.copyWith(
                isPlaying: true,
                isBuffering: false,
                streamStatus: LiveStreamStatus.live,
                clearError: true,
              ),
            );
            return;
          }
          _emit(_snapshot.copyWith(isPlaying: playing));
          return;
        }
        _emit(_snapshot.copyWith(isPlaying: playing));
        if (!playing) {
          _saveResumeNow();
        }
      }),
    );
    _subscriptions.add(
      _player.processingStateStream.listen((state) {
        final buffering =
            state == ProcessingState.loading ||
            state == ProcessingState.buffering;
        if (_snapshot.isLiveStream) {
          if (state == ProcessingState.ready) {
            if (_player.playing) {
              _reconnectAttempts = 0;
            }
            _emit(
              _snapshot.copyWith(
                isBuffering: false,
                streamStatus: _player.playing
                    ? LiveStreamStatus.live
                    : (_userPausedOrStopped
                          ? LiveStreamStatus.idle
                          : LiveStreamStatus.connecting),
                clearError: true,
              ),
            );
          } else if (buffering) {
            _emit(
              _snapshot.copyWith(
                isBuffering: true,
                streamStatus: LiveStreamStatus.connecting,
              ),
            );
          } else if ((state == ProcessingState.idle ||
                  state == ProcessingState.completed) &&
              !_userPausedOrStopped &&
              !_disposed) {
            _scheduleLiveReconnect();
          }
          return;
        }
        _emit(_snapshot.copyWith(isBuffering: buffering));
        if (state == ProcessingState.completed) {
          unawaited(_handlePlaybackCompleted());
        }
      }),
    );
    _subscriptions.add(
      _player.currentIndexStream.listen((index) {
        if (index == null ||
            _snapshot.playbackTier != AyahPlaybackTier.verseByVerse) {
          return;
        }
        final ayah = index + 1;
        if (!_manualAyahTransition &&
            _snapshot.repeatMode == AudioRepeatMode.ayah &&
            _snapshot.repeatCount.count > 1 &&
            ayah != _snapshot.ayahNumber &&
            _snapshot.currentRepeatIteration < _snapshot.repeatCount.count) {
          final nextIter = _snapshot.currentRepeatIteration + 1;
          _manualAyahTransition = true;
          _emit(_snapshot.copyWith(currentRepeatIteration: nextIter));
          unawaited(
            _player
                .seek(Duration.zero, index: _snapshot.ayahNumber - 1)
                .whenComplete(() => _manualAyahTransition = false),
          );
          return;
        }
        if (!_manualAyahTransition &&
            _snapshot.repeatMode == AudioRepeatMode.range &&
            ayah > _snapshot.rangeEndAyah) {
          final canLoop =
              _snapshot.repeatCount == AyahRepeatCount.infinite ||
              _snapshot.currentRepeatIteration < _snapshot.repeatCount.count;
          if (canLoop) {
            final nextIter = _snapshot.currentRepeatIteration + 1;
            _emit(_snapshot.copyWith(currentRepeatIteration: nextIter));
            unawaited(seekToAyah(_snapshot.rangeStartAyah));
            return;
          }
        }
        _manualAyahTransition = false;
        _emit(
          _snapshot.copyWith(
            ayahNumber: ayah,
            currentRepeatIteration: ayah == _snapshot.ayahNumber
                ? _snapshot.currentRepeatIteration
                : 1,
          ),
        );
        _cacheVerseInBackground(ayah);
        _updateMediaItem();
      }),
    );
  }

  final AudioDownloadManager _downloadManager;
  final AyatTimingRepository? _timingRepository;
  final AyahAudioCacheManager? _ayahCacheManager;
  final AudioPlayer _player;
  final Future<Uri?> Function(QuranReciter reciter)? portraitFileResolver;
  final void Function(
    String reciterId,
    int surahId,
    Duration position,
    Duration duration,
  )?
  onPositionSaved;

  /// Optional supplier of the live Android Auto browse tree (favorites, radio,
  /// Hafs reciters, Warsh reciters).
  final AndroidAutoMediaTree Function()? mediaTreeBuilder;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final StreamController<QuranAudioSnapshot> _snapshotController =
      StreamController<QuranAudioSnapshot>.broadcast();

  QuranAudioSnapshot _snapshot = const QuranAudioSnapshot();
  bool _audioSessionConfigured = false;
  bool _wasPlayingBeforeInterruption = false;
  bool _disposed = false;
  bool _userPausedOrStopped = false;
  bool _manualAyahTransition = false;
  bool _isTimingSeeking = false;
  int _playbackToken = 0;
  SurahAyatTiming? _activeTiming;
  List<int>? _activeWarshHafsRefs;
  QuranRiwayah _activeTextRiwayah = QuranRiwayah.hafs;
  Timer? _sleepTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  String? _activeLiveId;
  String? _activeLiveTitle;
  String? _activeLiveSubtitle;
  String? _activeLiveUrl;
  DateTime? _sleepDeadline;
  DateTime _lastResumeSaveAt = DateTime.fromMillisecondsSinceEpoch(0);
  Uri? _activeArtworkUri;
  List<({String reciterId, int surahId, String surahNameAr, int totalAyahs})>
  _surahQueue = const [];
  int _surahQueueIndex = -1;

  static const Duration _fadeOutWindow = Duration(seconds: 5);
  static const List<Duration> _reconnectDelays = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 6),
  ];
  static const List<int> supportedSleepMinutes = [5, 10, 15, 30, 45, 60];

  QuranAudioSnapshot get snapshot => _snapshot;
  Stream<QuranAudioSnapshot> get snapshotStream => _snapshotController.stream;

  void _emit(QuranAudioSnapshot next) {
    _snapshot = next;
    if (!_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempts = 0;
  }

  void _scheduleLiveReconnect() {
    if (_disposed ||
        _userPausedOrStopped ||
        !_snapshot.isLiveStream ||
        _activeLiveUrl == null ||
        _reconnectTimer != null) {
      return;
    }
    if (_reconnectAttempts >= _reconnectDelays.length) {
      _emit(
        _snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          streamStatus: LiveStreamStatus.disconnected,
          errorMessage: 'انقطع البث المباشر. تحقّق من الاتصال بالإنترنت ثم اضغط إعادة الاتصال.',
        ),
      );
      return;
    }
    final delay = _reconnectDelays[_reconnectAttempts++];
    _emit(
      _snapshot.copyWith(
        isBuffering: true,
        streamStatus: LiveStreamStatus.connecting,
        clearError: true,
      ),
    );
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      unawaited(_attemptLiveReconnect());
    });
  }

  Future<void> _attemptLiveReconnect() async {
    if (_disposed || _userPausedOrStopped || _activeLiveUrl == null) {
      return;
    }
    try {
      await _player.setAudioSource(AudioSource.uri(Uri.parse(_activeLiveUrl!)));
      await _player.setLoopMode(LoopMode.off);
      await _player.setSpeed(1.0);
      await _player.play();
    } on Object {
      if (!_userPausedOrStopped && !_disposed) {
        _scheduleLiveReconnect();
      }
    }
  }

  void _maybeSaveResumePosition(Duration position) {
    if (_snapshot.isAyahByAyah ||
        !_snapshot.isActive ||
        _snapshot.isLiveStream ||
        _snapshot.isDirectAudio) {
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastResumeSaveAt).inSeconds < 5) {
      return;
    }
    _lastResumeSaveAt = now;
    onPositionSaved?.call(
      _snapshot.reciter.id,
      _snapshot.surahId,
      position,
      _snapshot.duration,
    );
  }

  void _saveResumeNow() {
    if (_snapshot.isAyahByAyah ||
        !_snapshot.isActive ||
        _snapshot.isLiveStream ||
        _snapshot.isDirectAudio) {
      return;
    }
    _lastResumeSaveAt = DateTime.now();
    onPositionSaved?.call(
      _snapshot.reciter.id,
      _snapshot.surahId,
      _snapshot.position,
      _snapshot.duration,
    );
  }

  Future<void> _resolveArtworkFor(QuranReciter reciter) async {
    final resolver = portraitFileResolver;
    if (resolver == null) {
      _activeArtworkUri = null;
      return;
    }
    try {
      final uri = await resolver(reciter);
      if (_disposed || _snapshot.reciter.id != reciter.id) {
        return;
      }
      if (uri != _activeArtworkUri) {
        _activeArtworkUri = uri;
        _updateMediaItem();
      }
    } on Object {
      // Never block playback if portrait fetch fails.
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

  /// Starts playing an ordered or shuffled MP3 full-surah queue (e.g. a playlist
  /// or all available surahs of a reciter).
  Future<void> playSurahQueue({
    required List<
      ({String reciterId, int surahId, String surahNameAr, int totalAyahs})
    >
    tracks,
    int initialIndex = 0,
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) {
      return;
    }
    final safeQueue = List.of(tracks);
    if (shuffle && safeQueue.length > 1) {
      final first = safeQueue.removeAt(
        initialIndex.clamp(0, safeQueue.length - 1),
      );
      safeQueue.shuffle();
      safeQueue.insert(0, first);
      _surahQueue = List.unmodifiable(safeQueue);
      _surahQueueIndex = 0;
    } else {
      _surahQueue = List.unmodifiable(safeQueue);
      _surahQueueIndex = initialIndex.clamp(0, _surahQueue.length - 1);
    }
    _emit(_snapshot.copyWith(shuffleEnabled: shuffle));
    final current = _surahQueue[_surahQueueIndex];
    await playSurah(
      reciter: QuranReciter.byId(current.reciterId),
      surahId: current.surahId,
      surahNameAr: current.surahNameAr,
      totalAyahs: current.totalAyahs,
      forceFullSurah: true,
      preserveQueue: true,
    );
  }

  void _cacheVerseInBackground(int displayAyahNumber) {
    final cache = _ayahCacheManager;
    final reciter = _snapshot.reciter;
    if (cache == null ||
        _snapshot.playbackTier != AyahPlaybackTier.verseByVerse ||
        !reciter.supportsAyahByAyah) {
      return;
    }
    final audioAyah = reciter.resolveAudioAyahNumber(
      displayAyahNumber,
      isWarshText: _activeTextRiwayah == QuranRiwayah.warsh,
      hafsRefAyahs: _activeWarshHafsRefs,
    );
    final url = reciter.ayahUrl(_snapshot.surahId, audioAyah);
    if (url == null) {
      return;
    }
    unawaited(
      cache.cacheAyah(
        reciterId: reciter.id,
        surahId: _snapshot.surahId,
        ayahNumber: audioAyah,
        url: url,
      ),
    );
  }

  void _handleTimingPosition(Duration position) {
    final timing = _activeTiming;
    if (_snapshot.playbackTier != AyahPlaybackTier.ayatTiming ||
        timing == null ||
        timing.isEmpty ||
        _isTimingSeeking ||
        (!_snapshot.isPlaying && !_player.playing)) {
      return;
    }

    // 1. Single-ayah repeat loop (`3× / 5× / ∞`) inside full-surah MP3.
    if (_snapshot.repeatMode == AudioRepeatMode.ayah) {
      final entry = timing.entryFor(_snapshot.ayahNumber);
      if (entry != null && position >= entry.endTime) {
        final canLoop =
            _snapshot.repeatCount == AyahRepeatCount.infinite ||
            _snapshot.currentRepeatIteration < _snapshot.repeatCount.count;
        if (canLoop) {
          final nextIter = _snapshot.currentRepeatIteration + 1;
          _isTimingSeeking = true;
          _emit(
            _snapshot.copyWith(
              currentRepeatIteration: nextIter,
              position: entry.startTime,
            ),
          );
          unawaited(
            _player
                .seek(entry.startTime)
                .whenComplete(() => _isTimingSeeking = false),
          );
          return;
        }
        // Finished requested finite repetitions — move to next ayah naturally.
        _emit(_snapshot.copyWith(currentRepeatIteration: 1));
      }
    }

    // 2. Range repeat loop (`rangeStartAyah..rangeEndAyah`) inside timed MP3.
    if (_snapshot.repeatMode == AudioRepeatMode.range) {
      final startEntry = timing.entryFor(_snapshot.rangeStartAyah);
      final endEntry = timing.entryFor(_snapshot.rangeEndAyah);
      if (startEntry != null &&
          endEntry != null &&
          position >= endEntry.endTime) {
        final canLoop =
            _snapshot.repeatCount == AyahRepeatCount.infinite ||
            _snapshot.currentRepeatIteration < _snapshot.repeatCount.count;
        if (canLoop) {
          final nextIter = _snapshot.currentRepeatIteration + 1;
          _isTimingSeeking = true;
          _emit(
            _snapshot.copyWith(
              ayahNumber: startEntry.ayahNumber,
              currentRepeatIteration: nextIter,
              position: startEntry.startTime,
            ),
          );
          unawaited(
            _player
                .seek(startEntry.startTime)
                .whenComplete(() => _isTimingSeeking = false),
          );
          return;
        }
      }
    }

    // 3. Live highlight auto-follow from millisecond position.
    final active = timing.findAyahAt(position);
    if (active != null && active.ayahNumber != _snapshot.ayahNumber) {
      final clamped = active.ayahNumber.clamp(1, _snapshot.totalAyahs);
      _emit(_snapshot.copyWith(ayahNumber: clamped, currentRepeatIteration: 1));
      _updateMediaItem();
    }
  }

  /// Starts playing from a specific ayah using the 3-tier hybrid engine:
  /// 1. Direct Verse-by-Verse (`EveryAyah`, atomic per-ayah disk cache).
  /// 2. MP3Quran Ayat Timing v3 (exact ms seek & live auto-follow).
  /// 3. Safe full-surah fallback with explicit notice.
  Future<void> playFromAyah({
    required QuranReciter reciter,
    required int surahId,
    required String surahNameAr,
    required int totalAyahs,
    required int startAyah,
    QuranRiwayah textRiwayah = QuranRiwayah.hafs,
    List<int>? warshHafsRefs,
    AudioRepeatMode? repeatMode,
    AyahRepeatCount? repeatCount,
    int? rangeStartAyah,
    int? rangeEndAyah,
  }) async {
    final token = ++_playbackToken;
    _saveResumeNow();
    _cancelReconnect();
    _userPausedOrStopped = false;
    _manualAyahTransition = false;
    _isTimingSeeking = false;
    _activeLiveId = null;
    _activeLiveTitle = null;
    _activeLiveSubtitle = null;
    _activeLiveUrl = null;
    _surahQueue = const [];
    _surahQueueIndex = -1;
    _activeTiming = null;
    _activeTextRiwayah = textRiwayah;
    _activeWarshHafsRefs = warshHafsRefs;
    await _ensureAudioSession();
    if (_disposed || token != _playbackToken) {
      return;
    }

    final safeTotal = totalAyahs.clamp(1, 286);
    final safeStart = startAyah.clamp(1, safeTotal);
    final effectiveRepeatMode = repeatMode ?? _snapshot.repeatMode;
    final effectiveRepeatCount = repeatCount ?? _snapshot.repeatCount;
    final safeRangeStart = (rangeStartAyah ?? safeStart).clamp(1, safeTotal);
    final safeRangeEnd = (rangeEndAyah ?? safeTotal).clamp(
      safeRangeStart,
      safeTotal,
    );

    if (!reciter.hasSurah(surahId)) {
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isPlaying: false,
          isBuffering: false,
          isAyahByAyah: false,
          playbackTier: AyahPlaybackTier.fullSurah,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          clearTimingFallbackNotice: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: safeStart,
          totalAyahs: safeTotal,
          errorMessage: 'هذه السورة غير متاحة حالياً في تسجيل هذا القارئ.',
        ),
      );
      return;
    }

    // Prefer exact native Warsh timing when reading Warsh text & reciter has
    // verified MP3Quran Ayat Timing (unless the reciter uses native Warsh EveryAyah).
    final preferTimingOverEveryAyah =
        textRiwayah == QuranRiwayah.warsh &&
        !reciter.usesWarshAyahNumbering &&
        reciter.supportsAyatTiming;

    // ─── Tier 1: Direct Verse-by-Verse (`EveryAyah`) ────────────────────────
    if (reciter.supportsAyahByAyah && !preferTimingOverEveryAyah) {
      await _startVerseByVerse(
        token: token,
        reciter: reciter,
        surahId: surahId,
        surahNameAr: surahNameAr,
        totalAyahs: safeTotal,
        startAyah: safeStart,
        repeatMode: effectiveRepeatMode,
        repeatCount: effectiveRepeatCount,
        rangeStartAyah: safeRangeStart,
        rangeEndAyah: safeRangeEnd,
        textRiwayah: textRiwayah,
        warshHafsRefs: warshHafsRefs,
      );
      return;
    }

    // ─── Tier 2: MP3Quran Ayat Timing v3 exact ms seeking ───────────────────
    if (reciter.supportsAyatTiming && _timingRepository != null) {
      _activeArtworkUri = null;
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isBuffering: true,
          isAyahByAyah: true,
          playbackTier: AyahPlaybackTier.ayatTiming,
          repeatMode: effectiveRepeatMode,
          repeatCount: effectiveRepeatCount,
          currentRepeatIteration: 1,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          clearTimingFallbackNotice: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: safeStart,
          totalAyahs: safeTotal,
          rangeStartAyah: safeRangeStart,
          rangeEndAyah: safeRangeEnd,
          clearError: true,
        ),
      );
      _updateMediaItem();
      unawaited(_resolveArtworkFor(reciter));

      final timingRes = await _timingRepository.getTiming(
        readId: reciter.ayatTimingReadId!,
        surahId: surahId,
      );
      if (_disposed || token != _playbackToken) {
        return;
      }

      final timing = timingRes.valueOrNull;
      final targetEntry = timing?.entryFor(safeStart);
      if (timing != null && targetEntry != null) {
        _activeTiming = timing;
        final localFile = await _downloadManager.getLocalSurahFile(
          reciter.id,
          surahId,
        );
        if (_disposed || token != _playbackToken) {
          return;
        }
        final useOffline = localFile != null;
        _emit(
          _snapshot.copyWith(
            isPlayingOffline: useOffline,
            position: targetEntry.startTime,
            clearTimingFallbackNotice: true,
          ),
        );
        try {
          if (useOffline) {
            await _player.setAudioSource(
              AudioSource.file(localFile.path),
              initialPosition: targetEntry.startTime,
            );
          } else {
            await _player.setAudioSource(
              AudioSource.uri(Uri.parse(reciter.surahUrl(surahId))),
              initialPosition: targetEntry.startTime,
            );
          }
          await _applyLoopMode(effectiveRepeatMode);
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
        return;
      }

      // If timing unavailable and reciter ALSO supports EveryAyah, try Tier 1!
      if (reciter.supportsAyahByAyah) {
        await _startVerseByVerse(
          token: token,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          totalAyahs: safeTotal,
          startAyah: safeStart,
          repeatMode: effectiveRepeatMode,
          repeatCount: effectiveRepeatCount,
          rangeStartAyah: safeRangeStart,
          rangeEndAyah: safeRangeEnd,
          textRiwayah: textRiwayah,
          warshHafsRefs: warshHafsRefs,
        );
        return;
      }
    }

    // ─── Tier 3: Safe Full-Surah Fallback ───────────────────────────────────
    await _startFullSurahFallback(
      token: token,
      reciter: reciter,
      surahId: surahId,
      surahNameAr: surahNameAr,
      totalAyahs: safeTotal,
      notice: reciter.supportsAyatTiming
          ? 'تعذّر جلب توقيت الآيات حالياً — يتم تشغيل السورة كاملة.'
          : 'تلاوة بالسورة كاملة لهذا القارئ.',
    );
  }

  Future<void> _startVerseByVerse({
    required int token,
    required QuranReciter reciter,
    required int surahId,
    required String surahNameAr,
    required int totalAyahs,
    required int startAyah,
    required AudioRepeatMode repeatMode,
    required AyahRepeatCount repeatCount,
    required int rangeStartAyah,
    required int rangeEndAyah,
    required QuranRiwayah textRiwayah,
    List<int>? warshHafsRefs,
  }) async {
    try {
      final cache = _ayahCacheManager;
      final cachedStart = cache != null
          ? await cache.getLocalAyahFile(
              reciter.id,
              surahId,
              reciter.resolveAudioAyahNumber(
                startAyah,
                isWarshText: textRiwayah == QuranRiwayah.warsh,
                hafsRefAyahs: startAyah == 1 ? warshHafsRefs : null,
              ),
            )
          : null;
      if (_disposed || token != _playbackToken) {
        return;
      }

      _activeArtworkUri = null;
      _activeTiming = null;
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isBuffering: true,
          isAyahByAyah: true,
          playbackTier: AyahPlaybackTier.verseByVerse,
          repeatMode: repeatMode,
          repeatCount: repeatCount,
          currentRepeatIteration: 1,
          isPlayingOffline: cachedStart != null,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          clearTimingFallbackNotice: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: startAyah,
          totalAyahs: totalAyahs,
          position: Duration.zero,
          duration: Duration.zero,
          rangeStartAyah: rangeStartAyah,
          rangeEndAyah: rangeEndAyah,
          clearError: true,
        ),
      );
      _updateMediaItem();
      unawaited(_resolveArtworkFor(reciter));

      final sources = <AudioSource>[];
      for (var ayah = 1; ayah <= totalAyahs; ayah++) {
        final audioAyah = reciter.resolveAudioAyahNumber(
          ayah,
          isWarshText: textRiwayah == QuranRiwayah.warsh,
          hafsRefAyahs: ayah == startAyah ? warshHafsRefs : null,
        );
        final local = cache != null
            ? await cache.getLocalAyahFile(reciter.id, surahId, audioAyah)
            : null;
        if (local != null) {
          sources.add(AudioSource.file(local.path));
        } else {
          sources.add(
            AudioSource.uri(Uri.parse(reciter.ayahUrl(surahId, audioAyah)!)),
          );
        }
      }
      if (_disposed || token != _playbackToken) {
        return;
      }
      _manualAyahTransition = true;
      await _player.setAudioSources(
        sources,
        initialIndex: startAyah - 1,
        initialPosition: Duration.zero,
      );
      _manualAyahTransition = false;
      _cacheVerseInBackground(startAyah);
      await _applyLoopMode(repeatMode);
      await _player.setSpeed(_snapshot.speed);
      await _player.play();
    } on Object {
      _manualAyahTransition = false;
      _emit(
        _snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          errorMessage: 'تعذّر تشغيل التلاوة. تحقّق من اتصال الإنترنت أو حمّل السورة للاستماع بدون إنترنت.',
        ),
      );
    }
  }

  Future<void> _startFullSurahFallback({
    required int token,
    required QuranReciter reciter,
    required int surahId,
    required String surahNameAr,
    required int totalAyahs,
    required String notice,
  }) async {
    try {
      final localFile = await _downloadManager.getLocalSurahFile(
        reciter.id,
        surahId,
      );
      if (_disposed || token != _playbackToken) {
        return;
      }
      final useOffline = localFile != null;
      _activeArtworkUri = null;
      _activeTiming = null;
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isBuffering: true,
          isAyahByAyah: false,
          playbackTier: AyahPlaybackTier.fullSurah,
          timingFallbackNotice: notice,
          isPlayingOffline: useOffline,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: 1,
          totalAyahs: totalAyahs,
          position: Duration.zero,
          duration: Duration.zero,
          clearError: true,
        ),
      );
      _updateMediaItem();
      unawaited(_resolveArtworkFor(reciter));

      if (useOffline) {
        await _player.setAudioSource(AudioSource.file(localFile.path));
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

  /// Switches the active reciter mid-playback while preserving the current
  /// surah and ayah position via the hybrid engine.
  Future<void> switchReciterKeepingAyah(
    QuranReciter newReciter, {
    QuranRiwayah? textRiwayah,
  }) async {
    if (!_snapshot.isPlayingQuranAudio) {
      return;
    }
    await playFromAyah(
      reciter: newReciter,
      surahId: _snapshot.surahId,
      surahNameAr: _snapshot.surahNameAr,
      totalAyahs: _snapshot.totalAyahs,
      startAyah: _snapshot.ayahNumber,
      textRiwayah: textRiwayah ?? _activeTextRiwayah,
      repeatMode: _snapshot.repeatMode,
      repeatCount: _snapshot.repeatCount,
      rangeStartAyah: _snapshot.rangeStartAyah,
      rangeEndAyah: _snapshot.rangeEndAyah,
    );
  }

  /// Starts playing a surah (prefers offline downloaded MP3 if available,
  /// otherwise ayah-by-ayah for Hafs or full-surah stream for Warsh/MP3 library).
  Future<void> playSurah({
    required QuranReciter reciter,
    required int surahId,
    required String surahNameAr,
    required int totalAyahs,
    int startAyah = 1,
    bool forceFullSurah = false,
    bool preserveQueue = false,
    Duration initialPosition = Duration.zero,
  }) async {
    final token = ++_playbackToken;
    _saveResumeNow();
    _cancelReconnect();
    _userPausedOrStopped = false;
    _manualAyahTransition = false;
    _isTimingSeeking = false;
    _activeLiveId = null;
    _activeLiveTitle = null;
    _activeLiveSubtitle = null;
    _activeLiveUrl = null;
    _activeTiming = null;
    if (!preserveQueue) {
      _surahQueue = const [];
      _surahQueueIndex = -1;
    }
    await _ensureAudioSession();
    if (_disposed || token != _playbackToken) {
      return;
    }
    final safeStart = startAyah.clamp(1, totalAyahs);
    if (!reciter.hasSurah(surahId)) {
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isPlaying: false,
          isBuffering: false,
          playbackTier: AyahPlaybackTier.fullSurah,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          clearTimingFallbackNotice: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          errorMessage: 'هذه السورة غير متاحة حالياً في تسجيل هذا القارئ.',
        ),
      );
      return;
    }

    try {
      final localFile = await _downloadManager.getLocalSurahFile(
        reciter.id,
        surahId,
      );
      if (_disposed || token != _playbackToken) {
        return;
      }

      final useOffline = localFile != null;
      final useAyahByAyah =
          !useOffline && !forceFullSurah && reciter.supportsAyahByAyah;

      _activeArtworkUri = null;
      _emit(
        _snapshot.copyWith(
          isActive: true,
          isBuffering: true,
          isAyahByAyah: useAyahByAyah,
          playbackTier: useAyahByAyah
              ? AyahPlaybackTier.verseByVerse
              : AyahPlaybackTier.fullSurah,
          currentRepeatIteration: 1,
          isPlayingOffline: useOffline,
          isLiveStream: false,
          streamStatus: LiveStreamStatus.idle,
          clearLiveStation: true,
          clearCustomMeta: true,
          clearTimingFallbackNotice: true,
          reciter: reciter,
          surahId: surahId,
          surahNameAr: surahNameAr,
          ayahNumber: safeStart,
          totalAyahs: totalAyahs,
          position: useAyahByAyah ? Duration.zero : initialPosition,
          duration: Duration.zero,
          rangeStartAyah: safeStart,
          rangeEndAyah: totalAyahs,
          clearError: true,
        ),
      );
      _updateMediaItem();
      unawaited(_resolveArtworkFor(reciter));

      if (useOffline) {
        await _player.setAudioSource(
          AudioSource.file(localFile.path),
          initialPosition: initialPosition,
        );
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
          initialPosition: initialPosition,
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

  /// Starts playing a live Quran/Islamic radio broadcast with bounded reconnect.
  Future<void> playLiveStream({
    required String id,
    required String title,
    required String subtitle,
    required String url,
  }) async {
    _saveResumeNow();
    _cancelReconnect();
    _surahQueue = const [];
    _surahQueueIndex = -1;
    _userPausedOrStopped = false;
    _activeLiveId = id;
    _activeLiveTitle = title;
    _activeLiveSubtitle = subtitle;
    _activeLiveUrl = url;
    _activeArtworkUri = null;
    await _ensureAudioSession();

    _emit(
      _snapshot.copyWith(
        isActive: true,
        isPlaying: false,
        isBuffering: true,
        isAyahByAyah: false,
        isPlayingOffline: false,
        isLiveStream: true,
        streamStatus: LiveStreamStatus.connecting,
        liveStationId: id,
        customTitleAr: title,
        customSubtitleAr: subtitle,
        surahId: 0,
        surahNameAr: title,
        ayahNumber: 1,
        totalAyahs: 1,
        position: Duration.zero,
        duration: Duration.zero,
        speed: 1.0,
        stopAtEndOfSurah: false,
        clearError: true,
      ),
    );
    _updateMediaItem();

    try {
      await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
      await _player.setLoopMode(LoopMode.off);
      await _player.setSpeed(1.0);
      await _player.play();
    } on Object {
      if (!_userPausedOrStopped && !_disposed) {
        _scheduleLiveReconnect();
      }
    }
  }

  /// Manually resets reconnect attempts and retries the active live station.
  Future<void> reconnectLiveStream() async {
    final id = _activeLiveId;
    final title = _activeLiveTitle;
    final subtitle = _activeLiveSubtitle;
    final url = _activeLiveUrl;
    if (id == null || title == null || subtitle == null || url == null) {
      return;
    }
    await playLiveStream(id: id, title: title, subtitle: subtitle, url: url);
  }

  /// Plays a standalone audio track (e.g. Ruqyah Shariah MP3), preferring local
  /// offline file when present.
  Future<void> playDirectAudio({
    required String id,
    required String title,
    required String subtitle,
    required String url,
    String? localFilePath,
  }) async {
    _saveResumeNow();
    _cancelReconnect();
    _surahQueue = const [];
    _surahQueueIndex = -1;
    _userPausedOrStopped = false;
    _activeLiveId = null;
    _activeLiveTitle = null;
    _activeLiveSubtitle = null;
    _activeLiveUrl = null;
    _activeArtworkUri = null;
    await _ensureAudioSession();

    final useOffline =
        localFilePath != null && File(localFilePath).existsSync();
    _emit(
      _snapshot.copyWith(
        isActive: true,
        isPlaying: false,
        isBuffering: true,
        isAyahByAyah: false,
        isPlayingOffline: useOffline,
        isLiveStream: false,
        streamStatus: LiveStreamStatus.idle,
        clearLiveStation: true,
        customTitleAr: title,
        customSubtitleAr: subtitle,
        surahId: 0,
        surahNameAr: title,
        ayahNumber: 1,
        totalAyahs: 1,
        position: Duration.zero,
        duration: Duration.zero,
        stopAtEndOfSurah: false,
        clearError: true,
      ),
    );
    _updateMediaItem();

    try {
      if (useOffline) {
        await _player.setAudioSource(AudioSource.file(localFilePath));
      } else {
        await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
      }
      await _player.setLoopMode(LoopMode.off);
      await _player.setSpeed(_snapshot.speed);
      await _player.play();
    } on Object {
      _emit(
        _snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          errorMessage: 'تعذّر تشغيل التسجيل الصوتي. تحقّق من الاتصال بالإنترنت أو حمّله للاستماع دون إنترنت.',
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
    if (_snapshot.isDirectAudio || _snapshot.isLiveStream) {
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
    } else if (!_snapshot.isAyahByAyah &&
        _surahQueue.isNotEmpty &&
        _surahQueueIndex >= 0 &&
        _surahQueueIndex < _surahQueue.length - 1) {
      await skipToNext();
    }
  }

  Future<void> _applyLoopMode(AudioRepeatMode mode) async {
    if (_snapshot.stopAtEndOfSurah ||
        _snapshot.isLiveStream ||
        _snapshot.isDirectAudio) {
      await _player.setLoopMode(LoopMode.off);
      return;
    }
    final isVerse = _snapshot.playbackTier == AyahPlaybackTier.verseByVerse;
    final loop = switch (mode) {
      AudioRepeatMode.off => LoopMode.off,
      AudioRepeatMode.ayah =>
        (isVerse && _snapshot.repeatCount == AyahRepeatCount.infinite)
            ? LoopMode.one
            : LoopMode.off,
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
    _emit(_snapshot.copyWith(repeatMode: mode, currentRepeatIteration: 1));
    await _applyLoopMode(mode);
  }

  /// Sets the loop count (`1×`, `3×`, `5×`, or `∞`) for ayah and range repeat.
  Future<void> setRepeatCount(AyahRepeatCount count) async {
    final nextMode = count == AyahRepeatCount.once
        ? (_snapshot.repeatMode == AudioRepeatMode.ayah
              ? AudioRepeatMode.off
              : _snapshot.repeatMode)
        : (_snapshot.repeatMode == AudioRepeatMode.range
              ? AudioRepeatMode.range
              : AudioRepeatMode.ayah);
    _emit(
      _snapshot.copyWith(
        repeatCount: count,
        repeatMode: nextMode,
        currentRepeatIteration: 1,
      ),
    );
    await _applyLoopMode(nextMode);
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
    AyahRepeatCount? count,
  }) async {
    final safeStart = startAyah.clamp(1, _snapshot.totalAyahs);
    final safeEnd = endAyah.clamp(safeStart, _snapshot.totalAyahs);
    _emit(
      _snapshot.copyWith(
        rangeStartAyah: safeStart,
        rangeEndAyah: safeEnd,
        repeatMode: AudioRepeatMode.range,
        repeatCount: count ?? AyahRepeatCount.infinite,
        currentRepeatIteration: 1,
      ),
    );
    await _applyLoopMode(AudioRepeatMode.range);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (_snapshot.isLiveStream) {
      return;
    }
    final safeSpeed = speed.clamp(0.5, 2.0);
    _emit(_snapshot.copyWith(speed: safeSpeed));
    await _player.setSpeed(safeSpeed);
  }

  Future<void> seekToAyah(int ayahNumber) async {
    if (!_snapshot.isAyahByAyah) {
      return;
    }
    final target = ayahNumber.clamp(1, _snapshot.totalAyahs);
    if (_snapshot.playbackTier == AyahPlaybackTier.ayatTiming &&
        _activeTiming != null) {
      final entry = _activeTiming!.entryFor(target);
      if (entry != null) {
        _isTimingSeeking = true;
        _emit(
          _snapshot.copyWith(
            ayahNumber: target,
            position: entry.startTime,
            currentRepeatIteration: 1,
          ),
        );
        try {
          await _player.seek(entry.startTime);
        } finally {
          _isTimingSeeking = false;
        }
        _updateMediaItem();
      }
      return;
    }
    _manualAyahTransition = true;
    try {
      await _player.seek(Duration.zero, index: target - 1);
    } finally {
      _manualAyahTransition = false;
    }
    _emit(
      _snapshot.copyWith(
        ayahNumber: target,
        position: Duration.zero,
        currentRepeatIteration: 1,
      ),
    );
    _cacheVerseInBackground(target);
    _updateMediaItem();
  }

  @override
  Future<void> play() async {
    await _ensureAudioSession();
    _userPausedOrStopped = false;
    if (_snapshot.isLiveStream &&
        _snapshot.streamStatus == LiveStreamStatus.disconnected) {
      await reconnectLiveStream();
      return;
    }
    _emit(_snapshot.copyWith(clearError: true));
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _userPausedOrStopped = true;
    _cancelReconnect();
    if (_snapshot.isLiveStream) {
      _emit(_snapshot.copyWith(streamStatus: LiveStreamStatus.idle));
    }
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    _playbackToken++;
    _saveResumeNow();
    _userPausedOrStopped = true;
    _manualAyahTransition = false;
    _isTimingSeeking = false;
    _activeTiming = null;
    _cancelReconnect();
    _activeLiveId = null;
    _activeLiveTitle = null;
    _activeLiveSubtitle = null;
    _activeLiveUrl = null;
    cancelSleepTimer();
    await _player.setVolume(1.0);
    await _player.stop();
    _emit(
      _snapshot.copyWith(
        isActive: false,
        isPlaying: false,
        isBuffering: false,
        isLiveStream: false,
        streamStatus: LiveStreamStatus.idle,
        currentRepeatIteration: 1,
        clearTimingFallbackNotice: true,
        clearLiveStation: true,
        clearCustomMeta: true,
      ),
    );
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_snapshot.isLiveStream) {
      return;
    }
    await _player.seek(position);
  }

  /// Seeks relative to the current position (e.g. `-10s` or `+10s`), clamped safely.
  Future<void> seekBy(Duration delta) async {
    if (_snapshot.isLiveStream) {
      return;
    }
    final maxDuration = _snapshot.duration > Duration.zero
        ? _snapshot.duration
        : (_player.duration ?? Duration.zero);
    final rawTarget = _player.position + delta;
    final clamped = rawTarget.isNegative
        ? Duration.zero
        : (maxDuration > Duration.zero && rawTarget > maxDuration
              ? maxDuration
              : rawTarget);
    await seek(clamped);
    _emit(_snapshot.copyWith(position: clamped));
  }

  /// Toggles shuffle mode for MP3 full-surah queue playback.
  Future<void> setShuffleEnabled({required bool enabled}) async {
    if (_surahQueue.length > 1 && enabled != _snapshot.shuffleEnabled) {
      final current = _surahQueueIndex.clamp(0, _surahQueue.length - 1);
      final currentTrack = _surahQueue[current];
      final reordered = List.of(_surahQueue)..removeAt(current);
      if (enabled) {
        reordered.shuffle();
      } else {
        reordered.sort((a, b) => a.surahId.compareTo(b.surahId));
      }
      reordered.insert(0, currentTrack);
      _surahQueue = List.unmodifiable(reordered);
      _surahQueueIndex = 0;
    }
    _emit(_snapshot.copyWith(shuffleEnabled: enabled));
  }

  @override
  Future<void> skipToNext() async {
    if (_snapshot.isLiveStream || _snapshot.isDirectAudio) {
      return;
    }
    if (_snapshot.playbackTier == AyahPlaybackTier.ayatTiming &&
        _snapshot.ayahNumber < _snapshot.totalAyahs) {
      await seekToAyah(_snapshot.ayahNumber + 1);
    } else if (_snapshot.isAyahByAyah && _player.hasNext) {
      _manualAyahTransition = true;
      try {
        await _player.seekToNext();
      } finally {
        _manualAyahTransition = false;
      }
    } else if (_snapshot.isAyahByAyah &&
        _snapshot.ayahNumber < _snapshot.totalAyahs) {
      await seekToAyah(_snapshot.ayahNumber + 1);
    } else if (!_snapshot.isAyahByAyah &&
        _surahQueue.isNotEmpty &&
        _surahQueueIndex >= 0 &&
        _surahQueueIndex < _surahQueue.length - 1) {
      _surahQueueIndex++;
      final next = _surahQueue[_surahQueueIndex];
      await playSurah(
        reciter: QuranReciter.byId(next.reciterId),
        surahId: next.surahId,
        surahNameAr: next.surahNameAr,
        totalAyahs: next.totalAyahs,
        forceFullSurah: true,
        preserveQueue: true,
      );
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.isLiveStream || _snapshot.isDirectAudio) {
      return;
    }
    if (_snapshot.playbackTier == AyahPlaybackTier.ayatTiming &&
        _snapshot.ayahNumber > 1) {
      await seekToAyah(_snapshot.ayahNumber - 1);
    } else if (_snapshot.isAyahByAyah && _player.hasPrevious) {
      _manualAyahTransition = true;
      try {
        await _player.seekToPrevious();
      } finally {
        _manualAyahTransition = false;
      }
    } else if (_snapshot.isAyahByAyah && _snapshot.ayahNumber > 1) {
      await seekToAyah(_snapshot.ayahNumber - 1);
    } else if (!_snapshot.isAyahByAyah &&
        _surahQueue.isNotEmpty &&
        _surahQueueIndex > 0 &&
        _player.position < const Duration(seconds: 4)) {
      _surahQueueIndex--;
      final prev = _surahQueue[_surahQueueIndex];
      await playSurah(
        reciter: QuranReciter.byId(prev.reciterId),
        surahId: prev.surahId,
        surahNameAr: prev.surahNameAr,
        totalAyahs: prev.totalAyahs,
        forceFullSurah: true,
        preserveQueue: true,
      );
    } else {
      await _player.seek(Duration.zero);
    }
  }

  void _updateMediaItem() {
    if (_snapshot.isLiveStream) {
      mediaItem.add(
        MediaItem(
          id: 'radio:${_snapshot.liveStationId ?? 'live'}',
          album: 'وِرد — إذاعات القرآن المباشرة',
          title: _snapshot.displayTitleAr,
          artist: _snapshot.customSubtitleAr ?? 'بث مباشر',
        ),
      );
      return;
    }
    if (_snapshot.isDirectAudio) {
      mediaItem.add(
        MediaItem(
          id: 'direct:${_snapshot.customTitleAr ?? 'audio'}',
          album: 'وِرد — الرقية الشرعية',
          title: _snapshot.displayTitleAr,
          artist: _snapshot.customSubtitleAr ?? '',
          duration: _player.duration,
        ),
      );
      return;
    }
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
        artUri: _activeArtworkUri,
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
    final isLive = _snapshot.isLiveStream;
    final hasSkip =
        !isLive &&
        !_snapshot.isDirectAudio &&
        (_snapshot.isAyahByAyah || _surahQueue.length > 1);

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (hasSkip) MediaControl.skipToPrevious,
          if (_player.playing) MediaControl.pause else MediaControl.play,
          if (hasSkip) MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: isLive
            ? const {}
            : const {
                MediaAction.seek,
                MediaAction.seekForward,
                MediaAction.seekBackward,
              },
        androidCompactActionIndices: hasSkip ? const [0, 1, 2] : const [0, 1],
        processingState: processingState,
        playing: _player.playing,
        updatePosition: isLive ? Duration.zero : _player.position,
        bufferedPosition: isLive ? Duration.zero : _player.bufferedPosition,
        speed: isLive ? 1.0 : _player.speed,
      ),
    );
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    final tree = mediaTreeBuilder?.call() ?? const AndroidAutoMediaTree();
    return tree.getChildren(parentMediaId);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    if (mediaId.startsWith(AndroidAutoMediaTree.playRadioPrefix)) {
      final stationId = mediaId.substring(
        AndroidAutoMediaTree.playRadioPrefix.length,
      );
      final station = QuranRadioStation.byId(stationId);
      if (station != null) {
        await playLiveStream(
          id: station.id,
          title: station.nameAr,
          subtitle: station.category.labelAr,
          url: station.streamUrl,
        );
      }
      return;
    }

    if (mediaId.startsWith(AndroidAutoMediaTree.playSurahPrefix)) {
      final spec = mediaId.substring(
        AndroidAutoMediaTree.playSurahPrefix.length,
      );
      final sep = spec.indexOf(':');
      if (sep <= 0) {
        return;
      }
      final reciterId = spec.substring(0, sep);
      final surahId = int.tryParse(spec.substring(sep + 1));
      if (surahId == null || surahId < 1 || surahId > 114) {
        return;
      }
      final reciter = QuranReciter.byId(reciterId);
      if (!reciter.hasSurah(surahId)) {
        return;
      }
      await playSurah(
        reciter: reciter,
        surahId: surahId,
        surahNameAr: AndroidAutoMediaTree.surahName(surahId),
        totalAyahs: 7,
        forceFullSurah: true,
      );
    }
  }

  /// Releases all stream subscriptions, timers, controllers, and the player.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _cancelReconnect();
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
