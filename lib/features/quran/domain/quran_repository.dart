import '../../../core/errors/result.dart';
import 'quran_entities.dart';

/// Repository contract for offline Quran seeding, browsing, FTS5 search, and bookmarks.
abstract interface class QuranRepository {
  /// Ensures the offline Tanzil Uthmani v1.1 + Simple Clean dataset and FTS5
  /// index exist in SQLite without blocking the UI thread.
  Future<Result<void>> ensureSeeded();

  Future<Result<QuranIntegrityStats>> getIntegrityStats();
  Future<Result<List<SurahInfo>>> getSurahs();
  Future<Result<MushafPageData>> getPage(int pageNumber);
  Future<Result<List<AyahEntry>>> getSurahAyahs(int surahId);
  Future<Result<List<JuzSummary>>> getJuzList();
  Future<Result<List<HizbSummary>>> getHizbList();
  Future<Result<List<QuranSearchHit>>> searchAyahs(String query);

  Stream<List<QuranBookmark>> watchBookmarks();
  Future<Result<void>> saveBookmark({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
  });
  Future<Result<void>> deleteBookmark(int bookmarkId);
  Future<Result<void>> deleteBookmarkByAyah({
    required int surahId,
    required int ayahNumber,
  });
}
