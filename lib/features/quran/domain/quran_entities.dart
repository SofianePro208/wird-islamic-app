import 'package:flutter/foundation.dart';

/// Shared constants for authentic Quran display and Basmalah rules.
abstract final class QuranConstants {
  static const int totalSurahs = 114;
  static const int totalAyahs = 6236;
  static const int totalPages = 604;
  static const int totalJuz = 30;
  static const int totalHizbs = 60;
  static const int totalHizbQuarters = 240;
  static const int totalSajdahs = 15;

  /// Verbatim Tanzil Uthmani v1.1 Basmalah displayed as an independent header
  /// before Ayah 1 for every surah except Al-Fatihah (1) and At-Tawbah (9).
  static const String basmalahUthmani =
      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

  /// Returns `true` when [surahId] should display an independent Basmalah
  /// banner above Ayah 1.
  ///
  /// - Surah 1 (Al-Fatihah): Basmalah IS Ayah 1, so no separate header.
  /// - Surah 9 (At-Tawbah): No Basmalah is displayed at all.
  /// - All other 112 surahs: Separate header before Ayah 1.
  static bool showBasmalahHeader(int surahId) => surahId != 1 && surahId != 9;
}

/// Supported Quran reading layouts.
enum QuranReadingMode {
  mushafPage('صفحات المصحف'),
  ayahList('قائمة الآيات');

  const QuranReadingMode(this.labelAr);
  final String labelAr;
}

/// Paper surface styles for comfortable reading in bright or dim settings.
enum QuranPaperStyle {
  themeDefault('تلقائي', 0x00000000, 0x00000000),
  ivory('عاجي مريح', 0xFFFFFCF6, 0xFF1A2220),
  sepia('الورق الدافئ', 0xFFF4E9D4, 0xFF2B2114),
  pure('أبيض نقي', 0xFFFFFFFF, 0xFF141B19),
  night('داكن هادئ', 0xFF121C1A, 0xFFECE7DC);

  const QuranPaperStyle(this.labelAr, this.bgArgb, this.textArgb);
  final String labelAr;
  final int bgArgb;
  final int textArgb;
}

/// Harmonious bookmark tag colors stored as ARGB integers in Drift.
enum BookmarkColorOption {
  emerald('زمردي', 0xFF0F5C4D),
  gold('ذهبي', 0xFFB88F42),
  indigo('كحلي', 0xFF2C4D75),
  crimson('عنّابي', 0xFF8C2D38);

  const BookmarkColorOption(this.labelAr, this.argb);
  final String labelAr;
  final int argb;

  static BookmarkColorOption fromArgb(int value) {
    return BookmarkColorOption.values.firstWhere(
      (c) => c.argb == value,
      orElse: () => BookmarkColorOption.emerald,
    );
  }
}

/// Surah metadata loaded from Drift.
@immutable
final class SurahInfo {
  const SurahInfo({
    required this.id,
    required this.nameAr,
    required this.nameTranslit,
    required this.revelationType,
    required this.ayahCount,
    required this.startPage,
  });

  final int id;
  final String nameAr;
  final String nameTranslit;
  final String revelationType;
  final int ayahCount;
  final int startPage;

  bool get isMeccan => revelationType == 'meccan';
  String get revelationLabelAr => isMeccan ? 'مكيّة' : 'مدنيّة';
}

/// Single Quran ayah entry with Uthmani display text and Simple Clean search text.
@immutable
final class AyahEntry {
  const AyahEntry({
    required this.id,
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbQuarter,
    required this.isSajdah,
    required this.textUthmani,
    required this.textSimpleClean,
  });

  final int id;
  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final int juzNumber;
  final int hizbQuarter;
  final bool isSajdah;
  final String textUthmani;
  final String textSimpleClean;

  int get hizbNumber => ((hizbQuarter - 1) ~/ 4) + 1;
}

/// Complete grouped data for one standard 604-page Mushaf view.
@immutable
final class MushafPageData {
  const MushafPageData({
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbNumber,
    required this.surahHeaders,
    required this.ayahs,
  });

  final int pageNumber;
  final int juzNumber;
  final int hizbNumber;
  final Map<int, SurahInfo> surahHeaders;
  final List<AyahEntry> ayahs;

  String get primarySurahName =>
      ayahs.isNotEmpty ? ayahs.first.surahNameAr : '';
}

/// Summary row for Juz index (1..30).
@immutable
final class JuzSummary {
  const JuzSummary({
    required this.juzNumber,
    required this.startPage,
    required this.startSurahId,
    required this.startSurahNameAr,
    required this.startAyahNumber,
  });

  final int juzNumber;
  final int startPage;
  final int startSurahId;
  final String startSurahNameAr;
  final int startAyahNumber;
}

/// Summary row for Hizb index (1..60).
@immutable
final class HizbSummary {
  const HizbSummary({
    required this.hizbNumber,
    required this.juzNumber,
    required this.startPage,
    required this.startSurahId,
    required this.startSurahNameAr,
    required this.startAyahNumber,
  });

  final int hizbNumber;
  final int juzNumber;
  final int startPage;
  final int startSurahId;
  final String startSurahNameAr;
  final int startAyahNumber;
}

/// Persisted color-coded ayah bookmark with optional personal note.
@immutable
final class QuranBookmark {
  const QuranBookmark({
    required this.id,
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.colorHex,
    required this.note,
    required this.textUthmani,
    required this.createdAt,
  });

  final int id;
  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final int colorHex;
  final String note;
  final String textUthmani;
  final DateTime createdAt;
}

/// Search match returned by SQLite FTS5 over normalized Simple Clean text.
@immutable
final class QuranSearchHit {
  const QuranSearchHit({
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.juzNumber,
    required this.textUthmani,
    required this.textSimpleClean,
  });

  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final int juzNumber;
  final String textUthmani;
  final String textSimpleClean;
}

/// Quantitative integrity summary used by automated verification tests.
@immutable
final class QuranIntegrityStats {
  const QuranIntegrityStats({
    required this.surahCount,
    required this.ayahCount,
    required this.pageCount,
    required this.juzCount,
    required this.hizbCount,
    required this.sajdahCount,
  });

  final int surahCount;
  final int ayahCount;
  final int pageCount;
  final int juzCount;
  final int hizbCount;
  final int sajdahCount;
}
