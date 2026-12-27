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

/// Hybrid ayah audio playback tier reported in reciter pickers and player UI.
enum AyahPlaybackTier {
  verseByVerse('آية بآية'),
  ayatTiming('توقيت دقيق'),
  fullSurah('تلاوة بالسورة كاملة');

  const AyahPlaybackTier(this.labelAr);
  final String labelAr;
}

/// Repetition count for single-ayah and ayah-range memorization loops.
enum AyahRepeatCount {
  once(1, '1×'),
  three(3, '3×'),
  five(5, '5×'),
  infinite(0, '∞');

  const AyahRepeatCount(this.count, this.labelAr);
  final int count;
  final String labelAr;

  AyahRepeatCount get next => switch (this) {
    AyahRepeatCount.once => AyahRepeatCount.three,
    AyahRepeatCount.three => AyahRepeatCount.five,
    AyahRepeatCount.five => AyahRepeatCount.infinite,
    AyahRepeatCount.infinite => AyahRepeatCount.once,
  };
}

/// Vocal delivery style for Quranic recitation editions.
enum RecitationStyle {
  murattal('مرتل'),
  mujawwad('مجود'),
  muallim('معلم');

  const RecitationStyle(this.labelAr);
  final String labelAr;

  static RecitationStyle fromKey(String? key) {
    return switch (key) {
      'mujawwad' => RecitationStyle.mujawwad,
      'muallim' => RecitationStyle.muallim,
      _ => RecitationStyle.murattal,
    };
  }
}

/// Top-level riwayah grouping across the full MP3Quran API v3 catalog.
enum ReciterRiwayahGroup {
  hafs('حفص'),
  warsh('ورش'),
  qalun('قالون'),
  duri('الدوري'),
  other('روايات أخرى');

  const ReciterRiwayahGroup(this.labelAr);
  final String labelAr;

  static ReciterRiwayahGroup fromKey(String? key) {
    return switch (key) {
      'hafs' => ReciterRiwayahGroup.hafs,
      'warsh' => ReciterRiwayahGroup.warsh,
      'qalun' => ReciterRiwayahGroup.qalun,
      'duri' => ReciterRiwayahGroup.duri,
      _ => ReciterRiwayahGroup.other,
    };
  }

  static ReciterRiwayahGroup fromRewayaId(int rewayaId) {
    if (rewayaId == 1) {
      return ReciterRiwayahGroup.hafs;
    }
    if (rewayaId == 2 || rewayaId == 10 || rewayaId == 18) {
      return ReciterRiwayahGroup.warsh;
    }
    if (rewayaId == 5 || rewayaId == 8) {
      return ReciterRiwayahGroup.qalun;
    }
    if (rewayaId == 12 || rewayaId == 13) {
      return ReciterRiwayahGroup.duri;
    }
    return ReciterRiwayahGroup.other;
  }
}

/// Exact MP3Quran v3 surah lists for the 2 partial Hafs editions so the app
/// never requests an unavailable file (zero 404 errors).
const Set<int> _kHazzaBalushiSurahs = <int>{
  1,
  6,
  8,
  12,
  13,
  14,
  15,
  17,
  18,
  19,
  20,
  21,
  22,
  25,
  29,
  30,
  31,
  32,
  34,
  35,
  36,
  37,
  38,
  39,
  40,
  41,
  42,
  43,
  44,
  45,
  46,
  47,
  49,
  50,
  51,
  52,
  53,
  54,
  55,
  56,
  57,
  61,
  63,
  67,
  68,
  69,
  70,
  71,
  72,
  73,
  74,
  75,
  76,
  77,
  78,
  79,
  80,
  81,
  82,
  83,
  84,
  85,
  86,
  87,
  88,
  89,
  90,
  91,
  92,
  93,
  94,
  95,
  96,
  97,
  98,
  99,
  100,
  101,
  102,
  103,
  104,
  105,
  106,
  107,
  108,
  109,
  110,
  111,
  112,
  113,
  114,
};

const Set<int> _kIslamSobhiSurahs = <int>{
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  38,
  41,
  42,
  43,
  44,
  46,
  47,
  48,
  49,
  50,
  51,
  52,
  53,
  54,
  55,
  56,
  57,
  58,
  59,
  60,
  61,
  62,
  63,
  64,
  66,
  67,
  68,
  69,
  70,
  71,
  72,
  73,
  74,
  75,
  76,
  77,
  78,
  79,
  80,
  81,
  82,
  83,
  84,
  85,
  86,
  87,
  88,
  89,
  90,
  91,
  92,
  93,
  94,
  95,
  96,
  97,
  98,
  99,
  100,
  101,
  102,
  103,
  104,
  105,
  106,
  107,
  108,
  109,
  110,
  111,
  112,
  113,
  114,
};

/// Verified Wikimedia Commons CC/PD portrait URLs fetched from Wikipedia/Commons APIs.
const String _kPortraitHusary =
    'https://upload.wikimedia.org/wikipedia/commons/7/70/Hussary.jpg';
const String _kPortraitAbdulBasit =
    'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6a/Abdul_Basit_Abd_us-Samad.jpg/330px-Abdul_Basit_Abd_us-Samad.jpg';
const String _kPortraitMinshawi =
    'https://upload.wikimedia.org/wikipedia/commons/thumb/e/ee/Elminshwey.jpg/330px-Elminshwey.jpg';
const String _kPortraitAlafasy =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/24/%D0%9C%D0%B8%D1%88%D0%B0%D1%80%D0%B8_%D0%A0%D0%B0%D1%88%D0%B8%D0%B4.jpg/330px-%D0%9C%D0%B8%D1%88%D0%B0%D1%80%D0%B8_%D0%A0%D0%B0%D1%88%D0%B8%D0%B4.jpg';
const String _kPortraitSudais =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/18/Abdul-Rahman_Al-Sudais_%28Cropped%2C_2011%29.jpg/330px-Abdul-Rahman_Al-Sudais_%28Cropped%2C_2011%29.jpg';
const String _kPortraitShuraim =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1e/The_IMAM_of_Holy_Mosque_in_Makka_Al_Mukarramah%2C_Saudi_Arabia%2C_Sheikh_Dr._Saud_Bin_Ibrahem_Al_Shuraim_meeting_the_Vice_President%2C_Shri_Mohd._Hamid_Ansari%2C_in_New_Delhi_on_March_03%2C_2012_%28cropped%29.jpg/330px-thumbnail.jpg';
const String _kPortraitMaher =
    'https://upload.wikimedia.org/wikipedia/commons/9/90/Maher_Al_Mueaqly.png';
const String _kPortraitYasserDosari =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8b/Yasser_Al-Dosari_%28cropped%29.jpg/330px-Yasser_Al-Dosari_%28cropped%29.jpg';
const String _kPortraitSaadGhamdi =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/43/Saad_al_Ghamdi.jpg/330px-Saad_al_Ghamdi.jpg';
const String _kPortraitNasserQatami =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/ca/%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg/330px-%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg';
const String _kPortraitAliJaber =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/81/Ali_J_image.jpeg/330px-Ali_J_image.jpeg';
const String _kPortraitKouchi =
    'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5e/%D8%B5%D9%88%D8%B1%D8%A9_%D9%84%D9%84%D9%82%D8%A7%D8%B1%D8%A6_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%A7%D9%84%D8%B9%D9%8A%D9%88%D9%86_%D8%A7%D9%84%D9%83%D9%88%D8%B4%D9%8A.jpeg/330px-%D8%B5%D9%88%D8%B1%D8%A9_%D9%84%D9%84%D9%82%D8%A7%D8%B1%D8%A6_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%A7%D9%84%D8%B9%D9%8A%D9%88%D9%86_%D8%A7%D9%84%D9%83%D9%88%D8%B4%D9%8A.jpeg';

/// Verified Quran reciter entry sourced from the official MP3Quran.net v3 API.
@immutable
final class QuranReciter {
  const QuranReciter({
    required this.id,
    required this.nameAr,
    required this.riwayah,
    required this.styleAr,
    required this.surahServerBaseUrl,
    this.riwayahGroup,
    this.rewayaId,
    this.style = RecitationStyle.murattal,
    this.countryAr = '',
    this.ayahServerBaseUrl,
    this.ayatTimingReadId,
    this.usesWarshAyahNumbering = false,
    this.portraitUrl,
    this.availableSurahIds,
  });

  final String id;
  final String nameAr;
  final AudioRiwayahPreference riwayah;
  final ReciterRiwayahGroup? riwayahGroup;
  final int? rewayaId;
  final RecitationStyle style;
  final String styleAr;
  final String countryAr;
  final String surahServerBaseUrl;
  final String? ayahServerBaseUrl;

  /// Verified MP3Quran Ayat Timing v3 `read` ID for exact ms seeking inside
  /// full-surah MP3 files when verse-by-verse files aren't preferred.
  final int? ayatTimingReadId;

  /// True when EveryAyah folder uses native Warsh ayah counts (e.g. `285` for
  /// Al-Baqarah) rather than Hafs (`286`).
  final bool usesWarshAyahNumbering;
  final String? portraitUrl;

  /// When `null`, all 114 surahs are verified available on [surahServerBaseUrl].
  final Set<int>? availableSurahIds;

  ReciterRiwayahGroup get effectiveRiwayahGroup =>
      riwayahGroup ??
      (riwayah == AudioRiwayahPreference.warsh
          ? ReciterRiwayahGroup.warsh
          : ReciterRiwayahGroup.hafs);

  int get effectiveRewayaId =>
      rewayaId ?? (riwayah == AudioRiwayahPreference.warsh ? 2 : 1);

  bool get supportsAyahByAyah => ayahServerBaseUrl != null;

  bool get supportsAyatTiming => ayatTimingReadId != null;

  AyahPlaybackTier get ayahPlaybackTier {
    if (supportsAyahByAyah) {
      return AyahPlaybackTier.verseByVerse;
    }
    if (supportsAyatTiming) {
      return AyahPlaybackTier.ayatTiming;
    }
    return AyahPlaybackTier.fullSurah;
  }

  bool get hasFullMushaf =>
      availableSurahIds == null || availableSurahIds!.length >= 114;

  int get availableSurahCount => availableSurahIds?.length ?? 114;

  String get availabilityBadgeAr =>
      hasFullMushaf ? 'مصحف كامل (114 سورة)' : '$availableSurahCount سورة';

  static QuranReciter? fromCompactCatalogJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final nameAr = (json['n'] as String?)?.trim() ?? '';
    final server = (json['u'] as String?)?.trim() ?? '';
    if (id.isEmpty || nameAr.isEmpty || !server.startsWith('http')) {
      return null;
    }
    final rw = (json['rw'] as num?)?.toInt() ?? 1;
    final group = json['rg'] is String
        ? ReciterRiwayahGroup.fromKey(json['rg'] as String)
        : ReciterRiwayahGroup.fromRewayaId(rw);
    final style = RecitationStyle.fromKey(json['st'] as String?);
    final styleAr = (json['sa'] as String?)?.trim() ?? group.labelAr;
    final rawSurahs = json['sl'];
    Set<int>? surahIds;
    if (rawSurahs is List<dynamic> && rawSurahs.isNotEmpty) {
      final parsed = <int>{
        for (final v in rawSurahs)
          if (v is num && v.toInt() >= 1 && v.toInt() <= 114) v.toInt(),
      };
      if (parsed.isNotEmpty && parsed.length < 114) {
        surahIds = Set<int>.unmodifiable(parsed);
      }
    }
    return QuranReciter(
      id: id,
      nameAr: nameAr,
      riwayah: group == ReciterRiwayahGroup.warsh
          ? AudioRiwayahPreference.warsh
          : AudioRiwayahPreference.hafs,
      riwayahGroup: group,
      rewayaId: rw,
      style: style,
      styleAr: styleAr,
      countryAr: (json['c'] as String?)?.trim() ?? '',
      surahServerBaseUrl: server.endsWith('/') ? server : '$server/',
      ayahServerBaseUrl: (json['ay'] as String?)?.trim(),
      ayatTimingReadId: (json['tr'] as num?)?.toInt(),
      usesWarshAyahNumbering: (json['awn'] as num?)?.toInt() == 1,
      portraitUrl: (json['p'] as String?)?.trim(),
      availableSurahIds: surahIds,
    );
  }

  Map<String, Object> toCompactCatalogJson() {
    final map = <String, Object>{
      'id': id,
      'n': nameAr,
      'rw': effectiveRewayaId,
      'rg': effectiveRiwayahGroup.name,
      'st': style.name,
      'sa': styleAr,
      'u': surahServerBaseUrl,
    };
    if (countryAr.isNotEmpty) {
      map['c'] = countryAr;
    }
    if (portraitUrl != null && portraitUrl!.isNotEmpty) {
      map['p'] = portraitUrl!;
    }
    if (ayahServerBaseUrl != null && ayahServerBaseUrl!.isNotEmpty) {
      map['ay'] = ayahServerBaseUrl!;
    }
    if (ayatTimingReadId != null) {
      map['tr'] = ayatTimingReadId!;
    }
    if (usesWarshAyahNumbering) {
      map['awn'] = 1;
    }
    if (!hasFullMushaf) {
      map['sl'] = orderedSurahIds;
    }
    return map;
  }

  bool hasSurah(int surahId) {
    if (surahId < 1 || surahId > 114) {
      return false;
    }
    return availableSurahIds == null || availableSurahIds!.contains(surahId);
  }

  List<int> get orderedSurahIds {
    final ids = availableSurahIds;
    if (ids == null) {
      return List<int>.generate(114, (index) => index + 1, growable: false);
    }
    final sorted = ids.toList()..sort();
    return List<int>.unmodifiable(sorted);
  }

  /// First prominent Arabic character used inside the Islamic geometric emblem.
  String get initialLetter {
    final cleaned = nameAr
        .replaceFirst('القارئ ', '')
        .replaceFirst('الشيخ ', '')
        .trim();
    if (cleaned.isEmpty) {
      return 'و';
    }
    return cleaned.substring(0, 1);
  }

  /// Builds the verified 3-digit padded MP3 URL for a full surah (`001.mp3..114.mp3`).
  String surahUrl(int surahId) {
    final safeId = surahId.clamp(1, 114);
    final code = safeId.toString().padLeft(3, '0');
    return '$surahServerBaseUrl$code.mp3';
  }

  /// Builds the verified EveryAyah URL (`001001.mp3..114006.mp3`).
  String? ayahUrl(int surahId, int ayahNumber) {
    final base = ayahServerBaseUrl;
    if (base == null) {
      return null;
    }
    final sCode = surahId.clamp(1, 114).toString().padLeft(3, '0');
    final aCode = ayahNumber.clamp(1, 286).toString().padLeft(3, '0');
    return '$base$sCode$aCode.mp3';
  }

  /// Maps a displayed ayah number safely when mixing Warsh text with a
  /// Hafs-numbered EveryAyah CDN folder (or vice versa) to prevent 404/mismatch.
  int resolveAudioAyahNumber(
    int displayAyahNumber, {
    bool isWarshText = false,
    List<int>? hafsRefAyahs,
  }) {
    if (isWarshText &&
        !usesWarshAyahNumbering &&
        hafsRefAyahs != null &&
        hafsRefAyahs.isNotEmpty) {
      return hafsRefAyahs.first.clamp(1, 286);
    }
    return displayAyahNumber.clamp(1, 286);
  }

  /// 34 live HTTP-200 verified MP3Quran.net v3 reciters (22 Hafs + 12 Warsh).
  static const List<QuranReciter> catalog = [
    // === Hafs 'an Asim (22 editions: Murattal & Mujawwad) ===
    QuranReciter(
      id: 'husary_hafs',
      nameAr: 'محمود خليل الحصري',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Husary_64kbps/',
      portraitUrl: _kPortraitHusary,
    ),
    QuranReciter(
      id: 'husary_hafs_mujawwad',
      nameAr: 'محمود خليل الحصري (مجود)',
      riwayah: AudioRiwayahPreference.hafs,
      style: RecitationStyle.mujawwad,
      styleAr: 'حفص عن عاصم • المصحف المجود',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r2/',
      portraitUrl: _kPortraitHusary,
    ),
    QuranReciter(
      id: 'minshawi_hafs',
      nameAr: 'محمد صديق المنشاوي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
      ayahServerBaseUrl:
          'https://everyayah.com/data/Minshawy_Murattal_128kbps/',
      portraitUrl: _kPortraitMinshawi,
    ),
    QuranReciter(
      id: 'minshawi_hafs_mujawwad',
      nameAr: 'محمد صديق المنشاوي (مجود)',
      riwayah: AudioRiwayahPreference.hafs,
      style: RecitationStyle.mujawwad,
      styleAr: 'حفص عن عاصم • المصحف المجود',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/muhammad-minshawi/r2/',
      portraitUrl: _kPortraitMinshawi,
    ),
    QuranReciter(
      id: 'abdulbasit_hafs',
      nameAr: 'عبد الباسط عبد الصمد',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/',
      ayahServerBaseUrl:
          'https://everyayah.com/data/Abdul_Basit_Murattal_64kbps/',
      portraitUrl: _kPortraitAbdulBasit,
    ),
    QuranReciter(
      id: 'abdulbasit_hafs_mujawwad',
      nameAr: 'عبد الباسط عبد الصمد (مجود)',
      riwayah: AudioRiwayahPreference.hafs,
      style: RecitationStyle.mujawwad,
      styleAr: 'حفص عن عاصم • المصحف المجود',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
      portraitUrl: _kPortraitAbdulBasit,
    ),
    QuranReciter(
      id: 'alafasy_hafs',
      nameAr: 'مشاري راشد العفاسي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'الكويت',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Alafasy_128kbps/',
      portraitUrl: _kPortraitAlafasy,
    ),
    QuranReciter(
      id: 'sudais_hafs',
      nameAr: 'عبد الرحمن السديس',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdulrahman-sudais/r1/',
      portraitUrl: _kPortraitSudais,
    ),
    QuranReciter(
      id: 'shuraim_hafs',
      nameAr: 'سعود الشريم',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/saud-shuraim/r1/',
      portraitUrl: _kPortraitShuraim,
    ),
    QuranReciter(
      id: 'maher_hafs',
      nameAr: 'ماهر المعيقلي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/',
      portraitUrl: _kPortraitMaher,
    ),
    QuranReciter(
      id: 'maher_hafs_mujawwad',
      nameAr: 'ماهر المعيقلي (مجود)',
      riwayah: AudioRiwayahPreference.hafs,
      style: RecitationStyle.mujawwad,
      styleAr: 'حفص عن عاصم • المصحف المجود',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/maher-muaiqly/r3/',
      portraitUrl: _kPortraitMaher,
    ),
    QuranReciter(
      id: 'yasser_dosari_hafs',
      nameAr: 'ياسر الدوسري',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-dosari/r1/',
      portraitUrl: _kPortraitYasserDosari,
    ),
    QuranReciter(
      id: 'nasser_qatami_hafs',
      nameAr: 'ناصر القطامي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/nasser-qatami/r1/',
      portraitUrl: _kPortraitNasserQatami,
    ),
    QuranReciter(
      id: 'saad_ghamdi_hafs',
      nameAr: 'سعد الغامدي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/saad-ghamdi/r1/',
      portraitUrl: _kPortraitSaadGhamdi,
    ),
    QuranReciter(
      id: 'fares_abbad_hafs',
      nameAr: 'فارس عباد',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'اليمن',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/fares-abbad/r1/',
    ),
    QuranReciter(
      id: 'muhammad_ayyub_hafs',
      nameAr: 'محمد أيوب',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-ayyub/r1/',
    ),
    QuranReciter(
      id: 'ahmad_ajmi_hafs',
      nameAr: 'أحمد بن علي العجمي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/ahmad-ajmi/r1/',
    ),
    QuranReciter(
      id: 'idrees_abkar_hafs',
      nameAr: 'إدريس أبكر',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/idrees-abkar/r1/',
    ),
    QuranReciter(
      id: 'ali_jaber_hafs',
      nameAr: 'علي جابر',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/ali-jaber/r1/',
      portraitUrl: _kPortraitAliJaber,
    ),
    QuranReciter(
      id: 'hazza_balushi_hafs',
      nameAr: 'هزاع البلوشي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل (91 سورة)',
      countryAr: 'عُمان',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/hazza-balushi/r1/',
      availableSurahIds: _kHazzaBalushiSurahs,
    ),
    QuranReciter(
      id: 'islam_sobhi_hafs',
      nameAr: 'إسلام صبحي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل (109 سور)',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/islam-sobhi/r1/',
      availableSurahIds: _kIslamSobhiSurahs,
    ),
    QuranReciter(
      id: 'badr_turki_hafs',
      nameAr: 'بدر التركي',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/badr-turki/r1/',
    ),

    // === Warsh 'an Nafi' (12 complete 114-surah verified editions) ===
    QuranReciter(
      id: 'yassen_warsh',
      nameAr: 'القارئ ياسين الجزائري',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'الجزائر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/yassen-jazairi/r1/',
    ),
    QuranReciter(
      id: 'kazabri_warsh',
      nameAr: 'عمر القزابري',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'المغرب',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/omar-kazabri/r1/',
    ),
    QuranReciter(
      id: 'husary_warsh',
      nameAr: 'محمود خليل الحصري (ورش)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r3/',
      portraitUrl: _kPortraitHusary,
    ),
    QuranReciter(
      id: 'abdulbasit_warsh',
      nameAr: 'عبد الباسط عبد الصمد (ورش)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r2/',
      portraitUrl: _kPortraitAbdulBasit,
    ),
    QuranReciter(
      id: 'kouchi_warsh',
      nameAr: 'العيون الكوشي',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'المغرب',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/laayoun-kouchi/r1/',
      portraitUrl: _kPortraitKouchi,
    ),
    QuranReciter(
      id: 'ibrahim_dosari_warsh',
      nameAr: 'إبراهيم الدوسري (ورش)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'السعودية',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/ibrahim-dosari/r1/',
    ),
    QuranReciter(
      id: 'rachid_belalia_warsh',
      nameAr: 'رشيد بلعالية',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'الجزائر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/rachid-belalia/r1/',
    ),
    QuranReciter(
      id: 'benkirane_warsh',
      nameAr: 'عبد المجيب بنكيران',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'المغرب',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/abdelmoujib-benkirane/r1/',
    ),
    QuranReciter(
      id: 'abdulkareem_warsh',
      nameAr: 'محمد عبد الكريم (ورش الأصبهاني)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • طريق الأصبهاني',
      countryAr: 'السودان',
      surahServerBaseUrl:
          'https://cdn.mp3quran.net/audio/muhammad-abdulkareem/r2/',
    ),
    QuranReciter(
      id: 'saayed_warsh',
      nameAr: 'محمد سايد',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'المغرب',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/muhammad-saayed/r1/',
    ),
    QuranReciter(
      id: 'gharbi_warsh',
      nameAr: 'مصطفى غربي',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • مرتل',
      countryAr: 'المغرب',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mustapha-gharbi/r1/',
    ),
    QuranReciter(
      id: 'deeban_warsh',
      nameAr: 'أحمد ديبان (ورش)',
      riwayah: AudioRiwayahPreference.warsh,
      styleAr: 'ورش عن نافع • طريق الأزرق',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r7/',
    ),
  ];

  static List<QuranReciter>? _extendedCatalog;
  static Map<String, QuranReciter>? _extendedById;

  /// Registers the full offline/refreshed MP3Quran v3 catalog (303+ moshafs)
  /// so [byId] and [activeCatalog] resolve every reciter seamlessly across
  /// player, downloads, Android Auto, and Universal Search.
  static void registerExtendedCatalog(List<QuranReciter> items) {
    if (items.isEmpty) {
      return;
    }
    _extendedCatalog = List<QuranReciter>.unmodifiable(items);
    _extendedById = <String, QuranReciter>{
      for (final r in catalog) r.id: r,
      for (final r in items) r.id: r,
    };
  }

  /// Active catalog (full 303+ MP3Quran catalog once loaded, curated 34 fallback before).
  static List<QuranReciter> get activeCatalog => _extendedCatalog ?? catalog;

  static QuranReciter byId(String id) {
    final ext = _extendedById;
    if (ext != null) {
      final hit = ext[id];
      if (hit != null) {
        return hit;
      }
    }
    return catalog.firstWhere(
      (reciter) => reciter.id == id,
      orElse: () => activeCatalog.first,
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

/// Connection status reported for live radio broadcasts.
enum LiveStreamStatus {
  idle('متوقف'),
  connecting('جاري الاتصال...'),
  live('بث مباشر'),
  disconnected('انقطع الاتصال');

  const LiveStreamStatus(this.labelAr);
  final String labelAr;
}

/// Immutable UI snapshot of active Quran recitation playback.
@immutable
final class QuranAudioSnapshot {
  const QuranAudioSnapshot({
    this.isActive = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isAyahByAyah = false,
    this.playbackTier = AyahPlaybackTier.fullSurah,
    this.repeatCount = AyahRepeatCount.once,
    this.currentRepeatIteration = 1,
    this.timingFallbackNotice,
    this.isPlayingOffline = false,
    this.shuffleEnabled = false,
    this.isLiveStream = false,
    this.streamStatus = LiveStreamStatus.idle,
    this.liveStationId,
    this.customTitleAr,
    this.customSubtitleAr,
    this.reciter = const QuranReciter(
      id: 'husary_hafs',
      nameAr: 'محمود خليل الحصري',
      riwayah: AudioRiwayahPreference.hafs,
      styleAr: 'حفص عن عاصم • مرتل',
      countryAr: 'مصر',
      surahServerBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      ayahServerBaseUrl: 'https://everyayah.com/data/Husary_64kbps/',
      portraitUrl: _kPortraitHusary,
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
  final AyahPlaybackTier playbackTier;
  final AyahRepeatCount repeatCount;
  final int currentRepeatIteration;
  final String? timingFallbackNotice;
  final bool isPlayingOffline;
  final bool shuffleEnabled;
  final bool isLiveStream;
  final LiveStreamStatus streamStatus;
  final String? liveStationId;
  final String? customTitleAr;
  final String? customSubtitleAr;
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

  bool get isDirectAudio => customTitleAr != null && !isLiveStream;

  bool get isPlayingQuranAudio => isActive && !isLiveStream && !isDirectAudio;

  String get displayTitleAr => customTitleAr ?? 'سورة $surahNameAr';

  QuranAudioSnapshot copyWith({
    bool? isActive,
    bool? isPlaying,
    bool? isBuffering,
    bool? isAyahByAyah,
    AyahPlaybackTier? playbackTier,
    AyahRepeatCount? repeatCount,
    int? currentRepeatIteration,
    String? timingFallbackNotice,
    bool clearTimingFallbackNotice = false,
    bool? isPlayingOffline,
    bool? shuffleEnabled,
    bool? isLiveStream,
    LiveStreamStatus? streamStatus,
    String? liveStationId,
    bool clearLiveStation = false,
    String? customTitleAr,
    String? customSubtitleAr,
    bool clearCustomMeta = false,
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
      playbackTier: playbackTier ?? this.playbackTier,
      repeatCount: repeatCount ?? this.repeatCount,
      currentRepeatIteration:
          currentRepeatIteration ?? this.currentRepeatIteration,
      timingFallbackNotice: clearTimingFallbackNotice
          ? null
          : (timingFallbackNotice ?? this.timingFallbackNotice),
      isPlayingOffline: isPlayingOffline ?? this.isPlayingOffline,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      isLiveStream: isLiveStream ?? this.isLiveStream,
      streamStatus: streamStatus ?? this.streamStatus,
      liveStationId: clearLiveStation
          ? null
          : (liveStationId ?? this.liveStationId),
      customTitleAr: clearCustomMeta
          ? null
          : (customTitleAr ?? this.customTitleAr),
      customSubtitleAr: clearCustomMeta
          ? null
          : (customSubtitleAr ?? this.customSubtitleAr),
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
