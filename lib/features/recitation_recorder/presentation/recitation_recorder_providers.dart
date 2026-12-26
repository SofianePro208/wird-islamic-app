import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../prayer_times/presentation/prayer_providers.dart';
import '../../quran/presentation/tafsir_audio_providers.dart';
import '../data/recitation_recorder_service.dart';
import '../domain/recorder_entities.dart';

final recitationRecorderServiceProvider = Provider<RecitationRecorderService>((
  ref,
) {
  return NativeRecitationRecorderService(
    bridge: ref.watch(wirdPlatformBridgeProvider),
  );
});

final class RecitationRecorderNotifier
    extends Notifier<RecitationRecorderState> {
  Timer? _elapsedTimer;

  @override
  RecitationRecorderState build() {
    final service = ref.watch(recitationRecorderServiceProvider);
    service.setPlaybackCompleteHandler((_) {
      if (!ref.mounted) return;
      state = state.copyWith(status: RecorderStatus.idle, clearPlayingId: true);
    });
    ref.onDispose(() {
      _stopTimer();
      service.setPlaybackCompleteHandler(null);
      unawaited(service.stopPlayback());
      unawaited(service.cancelRecording());
    });
    unawaited(_refreshListAsync());
    return const RecitationRecorderState();
  }

  Future<void> _refreshListAsync() async {
    final list = await ref
        .read(recitationRecorderServiceProvider)
        .listRecordings();
    if (!ref.mounted) return;
    state = state.copyWith(recordings: list);
  }

  Future<void> refresh() => _refreshListAsync();

  void _startTimer() {
    _stopTimer();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted || state.status != RecorderStatus.recording) {
        _stopTimer();
        return;
      }
      state = state.copyWith(elapsedSeconds: state.elapsedSeconds + 1);
    });
  }

  void _stopTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  /// Requests `RECORD_AUDIO` only when called, pauses active Quran recitation
  /// to protect Audio Focus, and starts local AAC/M4A capture.
  Future<bool> startRecording({
    required int surahId,
    required String surahNameAr,
    required int ayahNumber,
    required int pageNumber,
  }) async {
    final service = ref.read(recitationRecorderServiceProvider);
    var granted = await service.hasPermission();
    if (!granted) {
      granted = await service.requestPermission();
    }
    if (!ref.mounted) return false;
    if (!granted) {
      state = state.copyWith(
        status: RecorderStatus.permissionDenied,
        errorMessage: 'يرجى السماح بصلاحية الميكروفون لتسجيل تلاوتك ومراجعتها.',
      );
      return false;
    }

    // Pause background Quran recitation so Audio Focus & speaker stay clean.
    try {
      await ref.read(quranAudioHandlerProvider).pause();
    } on Object {
      // Safe no-op if audio handler is idle or mocked.
    }

    final started = await service.startRecording(
      surahId: surahId,
      surahNameAr: surahNameAr,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
    );
    if (!ref.mounted) return false;
    if (!started) {
      state = state.copyWith(
        status: RecorderStatus.error,
        errorMessage: 'تعذّر بدء التسجيل الصوتي حالياً.',
      );
      return false;
    }

    state = state.copyWith(
      status: RecorderStatus.recording,
      elapsedSeconds: 0,
      clearPlayingId: true,
      clearError: true,
    );
    _startTimer();
    return true;
  }

  Future<RecitationRecording?> stopRecording() async {
    _stopTimer();
    final saved = await ref
        .read(recitationRecorderServiceProvider)
        .stopRecording();
    if (!ref.mounted) return saved;
    final list = await ref
        .read(recitationRecorderServiceProvider)
        .listRecordings();
    if (!ref.mounted) return saved;
    state = state.copyWith(
      status: RecorderStatus.idle,
      elapsedSeconds: 0,
      recordings: saved != null && !list.any((r) => r.id == saved.id)
          ? [saved, ...list]
          : list,
      clearError: true,
    );
    return saved;
  }

  Future<void> playRecording(String id) async {
    if (state.status == RecorderStatus.recording) {
      return;
    }
    if (state.playingRecordingId == id &&
        state.status == RecorderStatus.playing) {
      await stopPlayback();
      return;
    }
    // Pause reciter playback before playing the user's own clip.
    try {
      await ref.read(quranAudioHandlerProvider).pause();
    } on Object {
      // Safe no-op.
    }
    final ok = await ref
        .read(recitationRecorderServiceProvider)
        .playRecording(id);
    if (!ref.mounted) return;
    if (ok) {
      state = state.copyWith(
        status: RecorderStatus.playing,
        playingRecordingId: id,
        clearError: true,
      );
    } else {
      state = state.copyWith(
        status: RecorderStatus.error,
        clearPlayingId: true,
        errorMessage: 'تعذّر تشغيل التسجيل.',
      );
    }
  }

  Future<void> stopPlayback() async {
    await ref.read(recitationRecorderServiceProvider).stopPlayback();
    if (!ref.mounted) return;
    state = state.copyWith(status: RecorderStatus.idle, clearPlayingId: true);
  }

  Future<void> deleteRecording(String id) async {
    await ref.read(recitationRecorderServiceProvider).deleteRecording(id);
    await _refreshListAsync();
  }

  Future<void> clearAll() async {
    _stopTimer();
    await ref.read(recitationRecorderServiceProvider).clearAllRecordings();
    if (!ref.mounted) return;
    state = const RecitationRecorderState();
  }
}

final recitationRecorderProvider =
    NotifierProvider<RecitationRecorderNotifier, RecitationRecorderState>(
      RecitationRecorderNotifier.new,
    );
