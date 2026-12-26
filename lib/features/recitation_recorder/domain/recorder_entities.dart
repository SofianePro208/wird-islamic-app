import 'package:flutter/foundation.dart';

/// Metadata for a local recitation self-check recording clip.
@immutable
final class RecitationRecording {
  const RecitationRecording({
    required this.id,
    required this.path,
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.durationMs,
    required this.sizeBytes,
    required this.createdAt,
  });

  factory RecitationRecording.fromMap(Map<Object?, Object?> map) {
    final createdMs = (map['createdAtMs'] as num?)?.toInt() ?? 0;
    return RecitationRecording(
      id: (map['id'] as String?) ?? '',
      path: (map['path'] as String?) ?? '',
      surahId: ((map['surahId'] as num?)?.toInt() ?? 1).clamp(1, 114),
      surahNameAr: (map['surahNameAr'] as String?) ?? '',
      ayahNumber: ((map['ayahNumber'] as num?)?.toInt() ?? 1).clamp(1, 300),
      pageNumber: ((map['pageNumber'] as num?)?.toInt() ?? 1).clamp(1, 604),
      durationMs: ((map['durationMs'] as num?)?.toInt() ?? 0).clamp(0, 3600000),
      sizeBytes: ((map['sizeBytes'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
      createdAt: createdMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(createdMs)
          : DateTime.now(),
    );
  }

  final String id;
  final String path;
  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final int durationMs;
  final int sizeBytes;
  final DateTime createdAt;

  String get durationLabel {
    final totalSeconds = (durationMs / 1000).round().clamp(0, 3600);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get sizeLabel {
    if (sizeBytes < 1024) {
      return '$sizeBytes ب';
    }
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} ك.ب';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }
}

enum RecorderStatus { idle, permissionDenied, recording, playing, error }

@immutable
final class RecitationRecorderState {
  const RecitationRecorderState({
    this.status = RecorderStatus.idle,
    this.elapsedSeconds = 0,
    this.playingRecordingId,
    this.recordings = const <RecitationRecording>[],
    this.errorMessage,
  });

  final RecorderStatus status;
  final int elapsedSeconds;
  final String? playingRecordingId;
  final List<RecitationRecording> recordings;
  final String? errorMessage;

  int get totalBytes => recordings.fold<int>(0, (sum, r) => sum + r.sizeBytes);

  RecitationRecorderState copyWith({
    RecorderStatus? status,
    int? elapsedSeconds,
    String? playingRecordingId,
    bool clearPlayingId = false,
    List<RecitationRecording>? recordings,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RecitationRecorderState(
      status: status ?? this.status,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      playingRecordingId: clearPlayingId
          ? null
          : (playingRecordingId ?? this.playingRecordingId),
      recordings: recordings ?? this.recordings,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
