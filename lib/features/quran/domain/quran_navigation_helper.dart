import '../../mushaf_scanned/domain/mushaf_edition_entities.dart';
import 'quran_entities.dart';

/// Pure navigation helper resolving Surah/Ayah deep links to exact Mushaf pages
/// so routes like Surah Al-Mulk (67) or Al-Kahf (18) never fall back to page 1
/// (Al-Fatihah) in either the text or scanned Mushaf reader.
abstract final class QuranNavigationHelper {
  /// Exact 1-based start pages for all 114 Surahs in the standard 604-page
  /// Hafs Madani Mushaf (derived directly from `assets/data/quran_seed.json`).
  static const List<int> hafsStartPages = <int>[
    1,
    2,
    50,
    77,
    106,
    128,
    151,
    177,
    187,
    208,
    221,
    235,
    249,
    255,
    262,
    267,
    282,
    293,
    305,
    312,
    322,
    332,
    342,
    350,
    359,
    367,
    377,
    385,
    396,
    404,
    411,
    415,
    418,
    428,
    434,
    440,
    446,
    453,
    458,
    467,
    477,
    483,
    489,
    496,
    499,
    502,
    507,
    511,
    515,
    518,
    520,
    523,
    526,
    528,
    531,
    534,
    537,
    542,
    545,
    549,
    551,
    553,
    554,
    556,
    558,
    560,
    562,
    564,
    566,
    568,
    570,
    572,
    574,
    575,
    577,
    578,
    580,
    582,
    583,
    585,
    586,
    587,
    587,
    589,
    590,
    591,
    591,
    592,
    593,
    594,
    595,
    595,
    596,
    596,
    597,
    597,
    598,
    598,
    599,
    599,
    600,
    600,
    601,
    601,
    601,
    602,
    602,
    602,
    603,
    603,
    603,
    604,
    604,
    604,
  ];

  /// Returns the verified 604-page Mushaf start page for [surahId] (`1..114`).
  static int startPageForSurah(int surahId) {
    final idx = surahId.clamp(1, hafsStartPages.length) - 1;
    return hafsStartPages[idx];
  }

  /// Resolves the destination page from an explicit valid [page] or [surahId].
  /// Guards against callers that default `page` to `1` while targeting a
  /// non-Al-Fatihah Surah (e.g., `page: 1, surahId: 67` -> `562`).
  static int resolvePage({int? page, int? surahId}) {
    final hasNonFatihaSurah =
        surahId != null && surahId > 1 && surahId <= QuranConstants.totalSurahs;
    if (page != null && page >= 1 && page <= QuranConstants.totalPages) {
      if (page == 1 && hasNonFatihaSurah) {
        return startPageForSurah(surahId);
      }
      return page;
    }
    if (surahId != null &&
        surahId >= 1 &&
        surahId <= QuranConstants.totalSurahs) {
      return startPageForSurah(surahId);
    }
    return 1;
  }

  /// Builds an explicit Quran reader route targeting either Text or Scanned
  /// Mushaf while preserving `page`, `surah`, and `ayah` query parameters.
  static String buildReadRoute({
    int? page,
    int? surahId,
    int? ayahNumber,
    bool flash = false,
    bool startHifz = false,
    int? hifzSurahId,
    bool preferScanned = false,
    int scannedTotalPages = QuranConstants.totalPages,
  }) {
    final resolved604Page = resolvePage(page: page, surahId: surahId);
    final query = <String, String>{};
    if (preferScanned) {
      final mappedPage = MushafPageSyncHelper.mapPage(
        page: resolved604Page,
        fromTotalPages: QuranConstants.totalPages,
        toTotalPages: scannedTotalPages,
      );
      query['page'] = '$mappedPage';
      if (surahId != null) query['surah'] = '$surahId';
      if (ayahNumber != null) query['ayah'] = '$ayahNumber';
      return Uri(path: '/quran/scanned', queryParameters: query).toString();
    }

    query['page'] = '$resolved604Page';
    if (surahId != null) query['surah'] = '$surahId';
    if (ayahNumber != null) query['ayah'] = '$ayahNumber';
    if (flash) query['flash'] = '1';
    if (startHifz) query['hifz'] = '1';
    if (hifzSurahId != null) query['hifzSurah'] = '$hifzSurahId';
    return Uri(path: '/quran/read', queryParameters: query).toString();
  }
}
