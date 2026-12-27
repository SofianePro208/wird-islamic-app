import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/domain/audio_entities.dart';

/// Filter mode for browsing the full MP3Quran v3 library by riwayah group.
enum ReciterRiwayahFilter {
  all('الكل'),
  hafs('حفص'),
  warsh('ورش'),
  qalun('قالون'),
  duri('الدوري'),
  other('روايات أخرى');

  const ReciterRiwayahFilter(this.labelAr);
  final String labelAr;
}

/// Filter mode for browsing by recitation style.
enum ReciterStyleFilter {
  all('الكل'),
  murattal('مرتل'),
  mujawwad('مجود'),
  muallim('معلم');

  const ReciterStyleFilter(this.labelAr);
  final String labelAr;
}

/// Lightweight track pointer saved inside playlists and resume history.
@immutable
final class AudioTrackRef {
  const AudioTrackRef({
    required this.reciterId,
    required this.surahId,
    required this.surahNameAr,
    this.totalAyahs = 7,
  });

  final String reciterId;
  final int surahId;
  final String surahNameAr;
  final int totalAyahs;

  String get key => '$reciterId:$surahId';

  Map<String, Object> toJson() => <String, Object>{
    'reciterId': reciterId,
    'surahId': surahId,
    'surahNameAr': surahNameAr,
    'totalAyahs': totalAyahs,
  };

  static AudioTrackRef? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final reciterId = (raw['reciterId'] as String?)?.trim() ?? '';
    final surahId = (raw['surahId'] as num?)?.toInt() ?? 0;
    final surahName = (raw['surahNameAr'] as String?)?.trim() ?? '';
    if (reciterId.isEmpty || surahId < 1 || surahId > 114) {
      return null;
    }
    return AudioTrackRef(
      reciterId: reciterId,
      surahId: surahId,
      surahNameAr: surahName.isEmpty ? 'سورة $surahId' : surahName,
      totalAyahs: ((raw['totalAyahs'] as num?)?.toInt() ?? 7).clamp(1, 286),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioTrackRef &&
          other.reciterId == reciterId &&
          other.surahId == surahId;

  @override
  int get hashCode => Object.hash(reciterId, surahId);
}

/// User-managed or built-in MP3 recitation playlist.
@immutable
final class AudioPlaylist {
  const AudioPlaylist({
    required this.id,
    required this.nameAr,
    this.tracks = const <AudioTrackRef>[],
    this.isSystem = false,
  });

  final String id;
  final String nameAr;
  final List<AudioTrackRef> tracks;
  final bool isSystem;

  AudioPlaylist copyWith({String? nameAr, List<AudioTrackRef>? tracks}) {
    return AudioPlaylist(
      id: id,
      nameAr: nameAr ?? this.nameAr,
      tracks: tracks ?? this.tracks,
      isSystem: isSystem,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'id': id,
    'nameAr': nameAr,
    'isSystem': isSystem,
    'tracks': tracks.map((t) => t.toJson()).toList(growable: false),
  };

  static AudioPlaylist? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    final nameAr = (raw['nameAr'] as String?)?.trim() ?? '';
    if (id.isEmpty || nameAr.isEmpty) {
      return null;
    }
    final rawTracks = raw['tracks'];
    final parsed = <AudioTrackRef>[];
    if (rawTracks is List) {
      for (final item in rawTracks) {
        final track = AudioTrackRef.fromJson(item);
        if (track != null && !parsed.contains(track)) {
          parsed.add(track);
        }
      }
    }
    return AudioPlaylist(
      id: id,
      nameAr: nameAr,
      isSystem: raw['isSystem'] is bool ? raw['isSystem'] as bool : false,
      tracks: List<AudioTrackRef>.unmodifiable(parsed),
    );
  }

  static const String favoritesPlaylistId = 'favorites';
  static const String sleepPlaylistId = 'sleep_surahs';

  static const List<AudioPlaylist> defaults = <AudioPlaylist>[
    AudioPlaylist(
      id: favoritesPlaylistId,
      nameAr: 'المفضلة الصوتية',
      isSystem: true,
    ),
    AudioPlaylist(
      id: sleepPlaylistId,
      nameAr: 'سور النوم',
      isSystem: true,
      tracks: <AudioTrackRef>[
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 67,
          surahNameAr: 'الملك',
          totalAyahs: 30,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 32,
          surahNameAr: 'السجدة',
          totalAyahs: 30,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 36,
          surahNameAr: 'يس',
          totalAyahs: 83,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 56,
          surahNameAr: 'الواقعة',
          totalAyahs: 96,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 112,
          surahNameAr: 'الإخلاص',
          totalAyahs: 4,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 113,
          surahNameAr: 'الفلق',
          totalAyahs: 5,
        ),
        AudioTrackRef(
          reciterId: 'alafasy_hafs',
          surahId: 114,
          surahNameAr: 'الناس',
          totalAyahs: 6,
        ),
      ],
    ),
  ];

  static String encodeList(List<AudioPlaylist> playlists) =>
      jsonEncode(playlists.map((p) => p.toJson()).toList(growable: false));

  static List<AudioPlaylist> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return defaults;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return defaults;
      }
      final parsed = <AudioPlaylist>[];
      for (final item in decoded) {
        final pl = AudioPlaylist.fromJson(item);
        if (pl != null) {
          parsed.add(pl);
        }
      }
      return parsed.isEmpty ? defaults : parsed;
    } on Object {
      return defaults;
    }
  }
}

/// Last playback timestamp saved for resuming a surah where the user paused.
@immutable
final class ResumePosition {
  const ResumePosition({
    required this.reciterId,
    required this.surahId,
    required this.positionMs,
    required this.durationMs,
    required this.updatedAtMs,
  });

  final String reciterId;
  final int surahId;
  final int positionMs;
  final int durationMs;
  final int updatedAtMs;

  String get key => '$reciterId:$surahId';

  double get progressFraction {
    if (durationMs <= 0) {
      return 0;
    }
    return (positionMs / durationMs).clamp(0.0, 1.0);
  }

  Map<String, int> toJson() => <String, int>{
    'surahId': surahId,
    'positionMs': positionMs,
    'durationMs': durationMs,
    'updatedAtMs': updatedAtMs,
  };

  static Map<String, ResumePosition> decodeMap(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const <String, ResumePosition>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const <String, ResumePosition>{};
      }
      final out = <String, ResumePosition>{};
      for (final entry in decoded.entries) {
        final val = entry.value;
        if (val is! Map<String, dynamic>) {
          continue;
        }
        final parts = entry.key.split(':');
        if (parts.length != 2) {
          continue;
        }
        final reciterId = parts[0];
        final surahId = int.tryParse(parts[1]) ?? 0;
        final pos = (val['positionMs'] as num?)?.toInt() ?? 0;
        final dur = (val['durationMs'] as num?)?.toInt() ?? 0;
        final upd = (val['updatedAtMs'] as num?)?.toInt() ?? 0;
        if (reciterId.isEmpty || surahId < 1 || surahId > 114 || pos < 1000) {
          continue;
        }
        out[entry.key] = ResumePosition(
          reciterId: reciterId,
          surahId: surahId,
          positionMs: pos,
          durationMs: dur,
          updatedAtMs: upd,
        );
      }
      return out;
    } on Object {
      return const <String, ResumePosition>{};
    }
  }

  static String encodeMap(Map<String, ResumePosition> map) =>
      jsonEncode(<String, Object>{
        for (final entry in map.entries) entry.key: entry.value.toJson(),
      });
}

/// Pure normalized reciter filtering shared between UI and unit tests.
List<QuranReciter> filterReciters({
  required List<QuranReciter> reciters,
  ReciterRiwayahFilter riwayahFilter = ReciterRiwayahFilter.all,
  ReciterStyleFilter styleFilter = ReciterStyleFilter.all,
  bool completeOnly = false,
  bool favoritesOnly = false,
  Set<String> favoriteIds = const <String>{},
  String query = '',
}) {
  final normalizedQuery = ArabicNormalizer.normalizeForSearch(query);
  return reciters
      .where((reciter) {
        final group = reciter.effectiveRiwayahGroup;
        if (riwayahFilter == ReciterRiwayahFilter.hafs &&
            group != ReciterRiwayahGroup.hafs) {
          return false;
        }
        if (riwayahFilter == ReciterRiwayahFilter.warsh &&
            group != ReciterRiwayahGroup.warsh) {
          return false;
        }
        if (riwayahFilter == ReciterRiwayahFilter.qalun &&
            group != ReciterRiwayahGroup.qalun) {
          return false;
        }
        if (riwayahFilter == ReciterRiwayahFilter.duri &&
            group != ReciterRiwayahGroup.duri) {
          return false;
        }
        if (riwayahFilter == ReciterRiwayahFilter.other &&
            group != ReciterRiwayahGroup.other) {
          return false;
        }
        if (styleFilter == ReciterStyleFilter.murattal &&
            reciter.style != RecitationStyle.murattal) {
          return false;
        }
        if (styleFilter == ReciterStyleFilter.mujawwad &&
            reciter.style != RecitationStyle.mujawwad) {
          return false;
        }
        if (styleFilter == ReciterStyleFilter.muallim &&
            reciter.style != RecitationStyle.muallim) {
          return false;
        }
        if (completeOnly && !reciter.hasFullMushaf) {
          return false;
        }
        if (favoritesOnly && !favoriteIds.contains(reciter.id)) {
          return false;
        }
        if (normalizedQuery.isNotEmpty) {
          final haystack = ArabicNormalizer.normalizeForSearch(
            '${reciter.nameAr} ${reciter.styleAr} ${reciter.countryAr} ${group.labelAr}',
          );
          if (!haystack.contains(normalizedQuery)) {
            return false;
          }
        }
        return true;
      })
      .toList(growable: false);
}

/// Formats byte sizes clearly for Arabic UI storage summaries.
String formatStorageSize(int bytes) {
  if (bytes <= 0) {
    return '0 ك.ب';
  }
  const kb = 1024;
  const mb = kb * 1024;
  const gb = mb * 1024;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(2)} ج.ب';
  }
  if (bytes >= mb) {
    return '${(bytes / mb).toStringAsFixed(1)} م.ب';
  }
  return '${(bytes / kb).toStringAsFixed(0)} ك.ب';
}

/// Item state inside the MP3 download queue.
enum Mp3QueueItemStatus {
  queued('في الانتظار'),
  downloading('جاري التحميل'),
  paused('متوقف مؤقتاً'),
  completed('مكتمل'),
  failed('تعذّر التحميل'),
  cancelled('ملغي');

  const Mp3QueueItemStatus(this.labelAr);
  final String labelAr;
}

@immutable
final class Mp3QueueItem {
  const Mp3QueueItem({
    required this.reciterId,
    required this.surahId,
    required this.surahNameAr,
    this.status = Mp3QueueItemStatus.queued,
    this.progress = 0.0,
    this.errorMessage,
  });

  final String reciterId;
  final int surahId;
  final String surahNameAr;
  final Mp3QueueItemStatus status;
  final double progress;
  final String? errorMessage;

  String get key => '$reciterId:$surahId';

  Mp3QueueItem copyWith({
    Mp3QueueItemStatus? status,
    double? progress,
    String? errorMessage,
    bool clearError = false,
  }) {
    return Mp3QueueItem(
      reciterId: reciterId,
      surahId: surahId,
      surahNameAr: surahNameAr,
      status: status ?? this.status,
      progress: (progress ?? this.progress).clamp(0.0, 1.0),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

@immutable
final class Mp3QueueState {
  const Mp3QueueState({
    this.items = const <Mp3QueueItem>[],
    this.isPaused = false,
    this.isProcessing = false,
  });

  final List<Mp3QueueItem> items;
  final bool isPaused;
  final bool isProcessing;

  int get completedCount =>
      items.where((i) => i.status == Mp3QueueItemStatus.completed).length;

  int get pendingCount => items
      .where(
        (i) =>
            i.status == Mp3QueueItemStatus.queued ||
            i.status == Mp3QueueItemStatus.downloading ||
            i.status == Mp3QueueItemStatus.paused,
      )
      .length;

  Mp3QueueItem? itemFor(String reciterId, int surahId) {
    final key = '$reciterId:$surahId';
    for (final item in items) {
      if (item.key == key) {
        return item;
      }
    }
    return null;
  }

  Mp3QueueState copyWith({
    List<Mp3QueueItem>? items,
    bool? isPaused,
    bool? isProcessing,
  }) {
    return Mp3QueueState(
      items: items ?? this.items,
      isPaused: isPaused ?? this.isPaused,
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }
}
