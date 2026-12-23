import 'package:flutter/foundation.dart';

import '../../../core/storage/user_preferences.dart';

/// Playback repeat mode for memorization and revision.
enum AudioRepeatMode {
  off('بدون تكرار'),
  ayah('تكرار الآية'),
  range('تكرار نطاق آيات'),
  surah('تكرار السورة');

  const AudioRepeatMode(this.labelAr);
  final String labelAr;
}

/// Verified Quran reciter entry supporting either Hafs (ayah-by-ayah + full
/// surah download) or Warsh (full-surah playback avoiding Madinan/Kufan mismatch).
@immutable
final class QuranReciter {
  const QuranReciter({
    required this.id,
    required this.nameAr,
    required this.riwayah,
    required this.styleAr,
    required this.surahServerBaseUrl,
    this.ayahServerBaseUrl,
  });

  final String id;
  final String nameAr;
  final AudioRiwayahPreference riwayah;
  final String styleAr;
  final String surahServerBaseUrl;
  final String? ayahServerBaseUrl;

  bool get supportsAyahByAyah => ayahServerBaseUrl != null;

  /// Builds the verified 3-digit padded MP3 URL for a full surah (`001.mp3..114.mp3`).
  String surahUrl(int surahId) {
    final code = surahId.toString().padLeft(3, '0');
    return '$surahServerBaseUrl$code.mp3';
  }

  /// Builds the verified EveryAyah URL (`001001.mp3..114006.mp3`) for Hafs reciters.
  String? ayahUrl(int surahId, int ayahNumber) {
    final base = ayahServerBaseUrl;
    if (base == null) {
      return null;
    }
    final sCode = surahId.toString().padLeft(3, '0');
    final aCode = ayahNumber.toString().padLeft(3, '0');
    return '$base$sCode$aCode.mp3';
  }

  static const List<QuranReciter> catalog = [
    // Hafs 'an Asim (EveryAyah 6,236 verified Kufan ayahs + MP3Quran full surah)
    QuranReciter(
      id: 'husary_hafs',
      nameAr: 'محمود خليل الحصري',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'مرتل • آية بآية وسورة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Husary_64kbps/',
    ),
    QuranReciter(
      id: 'minshawi_hafs',
      nameAr: 'محمد صديق المنشاوي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'مرتل • آية بآية وسورة',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
      ayahServerBaseUrl:
          'https://everyayah.com/data/Minshawy_Murattal_128kbps/',
    ),
    QuranReciter(
      id: 'alafasy_hafs',
      nameAr: 'مشاري راشد العفاسي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'مرتل • آية بآية وسورة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Alafasy_128kbps/',
    ),
    QuranReciter(
      id: 'abdulbasit_hafs',
      nameAr: 'عبد الباسط عبد الصمد',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'مرتل • آية بآية وسورة',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/',
      ayahServerBaseUrl:
          'https://everyayah.com/data/Abdul_Basit_Murattal_64kbps/',
    ),
    // Warsh 'an Nafi' (MP3Quran full-surah playback for all 114 surahs)
    QuranReciter(
      id: 'yassen_warsh',
      nameAr: 'القارئ ياسين الجزائري',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • سورة كاملة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/yassen-jazairi/r1/',
    ),
    QuranReciter(
      id: 'kazabri_warsh',
      nameAr: 'عمر القزابري',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • سورة كاملة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/omar-kazabri/r1/',
    ),
    QuranReciter(
      id: 'husary_warsh',
      nameAr: 'محمود خليل الحصري (ورش)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • سورة كاملة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r3/',
    ),
  ];

  static QuranReciter byId(String id) {
    return catalog.firstWhere(
      (reciter) => reciter.id == id,
      orElse: () => catalog.first,
    );
  }

  static List<QuranReciter> forRiwayah(AudioRiwayahPreference riwayah) {
    return catalog.where((r) => r.riwayah == riwayah).toList(growable: false);
  }
}

/// Describes one locally downloaded surah audio file.
@immutable
final class DownloadedSurahAudio {
  const DownloadedSurahAudio({
    required this.reciterId,
    required this.surahId,
    required this.filePath,
    required this.bytes,
  });

  final String reciterId;
  final int surahId;
  final String filePath;
  final int bytes;
}

/// Immutable UI snapshot of active Quran recitation playback.
@immutable
final class QuranAudioSnapshot {
  const QuranAudioSnapshot({
    this.isActive = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isAyahByAyah = false,
    this.isPlayingOffline = false,
    this.reciter = const QuranReciter(
      id: 'husary_hafs',
      nameAr: 'محمود خليل الحصري',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'مرتل • آية بآية وسورة',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Husary_64kbps/',
    ),
    this.surahId = 1,
    this.surahNameAr = 'الفاتحة',
    this.ayahNumber = 1,
    this.totalAyahs = 7,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.repeatMode = AudioRepeatMode.off,
    this.rangeStartAyah = 1,
    this.rangeEndAyah = 7,
    this.sleepTimerRemaining,
    this.stopAtEndOfSurah = false,
    this.errorMessage,
  });

  final bool isActive;
  final bool isPlaying;
  final bool isBuffering;
  final bool isAyahByAyah;
  final bool isPlayingOffline;
  final QuranReciter reciter;
  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int totalAyahs;
  final Duration position;
  final Duration duration;
  final double speed;
  final AudioRepeatMode repeatMode;
  final int rangeStartAyah;
  final int rangeEndAyah;
  final Duration? sleepTimerRemaining;
  final bool stopAtEndOfSurah;
  final String? errorMessage;

  bool get hasActiveSleepTimer =>
      sleepTimerRemaining != null || stopAtEndOfSurah;

  QuranAudioSnapshot copyWith({
    bool? isActive,
    bool? isPlaying,
    bool? isBuffering,
    bool? isAyahByAyah,
    bool? isPlayingOffline,
    QuranReciter? reciter,
    int? surahId,
    String? surahNameAr,
    int? ayahNumber,
    int? totalAyahs,
    Duration? position,
    Duration? duration,
    double? speed,
    AudioRepeatMode? repeatMode,
    int? rangeStartAyah,
    int? rangeEndAyah,
    Duration? sleepTimerRemaining,
    bool clearSleepTimer = false,
    bool? stopAtEndOfSurah,
    String? errorMessage,
    bool clearError = false,
  }) {
    return QuranAudioSnapshot(
      isActive: isActive ?? this.isActive,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      isAyahByAyah: isAyahByAyah ?? this.isAyahByAyah,
      isPlayingOffline: isPlayingOffline ?? this.isPlayingOffline,
      reciter: reciter ?? this.reciter,
      surahId: surahId ?? this.surahId,
      surahNameAr: surahNameAr ?? this.surahNameAr,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      totalAyahs: totalAyahs ?? this.totalAyahs,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      repeatMode: repeatMode ?? this.repeatMode,
      rangeStartAyah: rangeStartAyah ?? this.rangeStartAyah,
      rangeEndAyah: rangeEndAyah ?? this.rangeEndAyah,
      sleepTimerRemaining: clearSleepTimer
          ? null
          : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      stopAtEndOfSurah: stopAtEndOfSurah ?? this.stopAtEndOfSurah,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
