import '../../../core/errors/result.dart';
import 'quran_entities.dart';

/// Repository contract for offline Quran seeding, browsing, search, and bookmarks
/// across both Hafs (Tanzil v1.1, 6,236 ayahs) and Warsh (KFGQPC v10, 6,214 ayahs).
abstract interface class QuranRepository {
  /// Ensures the offline Tanzil Uthmani v1.1 + Simple Clean Hafs dataset and
  /// best available search index exist in SQLite without blocking the UI thread.
  Future<Result<void>> ensureSeeded();

  /// Ensures the offline KFGQPC Warsh v10 dataset and independent search index
  /// exist in SQLite without blocking the UI thread.
  Future<Result<void>> ensureWarshSeeded();

  Future<Result<QuranIntegrityStats>> getIntegrityStats({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<SurahInfo>>> getSurahs({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<MushafPageData>> getPage(
    int pageNumber, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<AyahEntry>>> getSurahAyahs(
    int surahId, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<JuzSummary>>> getJuzList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<HizbSummary>>> getHizbList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<HizbQuarterSummary>>> getHizbQuarterList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<AyahEntry>> getAyahLocation({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<List<QuranSearchHit>>> searchAyahs(
    String query, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });

  Stream<List<QuranBookmark>> watchBookmarks();
  Future<Result<void>> saveBookmark({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
  Future<Result<void>> deleteBookmark(int bookmarkId);
  Future<Result<void>> deleteBookmarkByAyah({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  });
}
