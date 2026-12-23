import 'dart:async';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/quran_entities.dart';
import '../domain/quran_repository.dart';
import 'quran_seed_parser.dart';

/// Runs UTF-8 JSON decoding (or gzip fallback) and Arabic normalization cleanly
/// in a background isolate without capturing repository state.
Future<ParsedQuranSeed> _parseInIsolate(Uint8List rawBytes) {
  return Isolate.run(() => parseQuranSeedBytes(rawBytes));
}

/// Offline Drift + SQLite implementation of [QuranRepository].
///
/// Seeds the complete Tanzil Uthmani v1.1 display text and Simple Clean search
/// index inside a background [Isolate] plus a single atomic database transaction
/// on first launch, then builds the best available search backend (`FTS5` ->
/// `FTS4` -> indexed `LIKE` fallback) so seeding never fails on devices lacking
/// optional SQLite virtual-table modules.
final class DriftQuranRepository implements QuranRepository {
  DriftQuranRepository({required this._db, AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AppDatabase _db;
  final AssetBundle _assetBundle;

  static const String seedAssetPath = 'assets/data/quran_seed.json';
  Completer<Result<void>>? _seedingCompleter;

  @override
  Future<Result<void>> ensureSeeded() async {
    final inFlight = _seedingCompleter;
    if (inFlight != null) {
      return inFlight.future;
    }

    final completer = Completer<Result<void>>();
    _seedingCompleter = completer;

    try {
      final countRow = await _db
          .customSelect('SELECT COUNT(*) AS cnt FROM ayahs;')
          .getSingle();
      final existingAyahs = countRow.read<int>('cnt');
      final surahCountRow = await _db
          .customSelect('SELECT COUNT(*) AS cnt FROM surahs;')
          .getSingle();
      final existingSurahs = surahCountRow.read<int>('cnt');

      if (existingAyahs == QuranConstants.totalAyahs &&
          existingSurahs == QuranConstants.totalSurahs) {
        // Check if existing rows from a prior schema v1 need textSimpleClean backfill.
        final missingCleanRow = await _db
            .customSelect(
              "SELECT COUNT(*) AS cnt FROM ayahs WHERE text_simple_clean = '';",
            )
            .getSingle();
        if (missingCleanRow.read<int>('cnt') == 0) {
          const ok = Success<void>(null);
          completer.complete(ok);
          return ok;
        }
      }

      final byteData = await _assetBundle.load(seedAssetPath);
      final rawBytes = Uint8List.fromList(
        byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        ),
      );

      final parsed = await _parseInIsolate(rawBytes);

      if (parsed.surahs.length != QuranConstants.totalSurahs ||
          parsed.ayahs.length != QuranConstants.totalAyahs) {
        const failure = StorageFailure(
          code: 'quran_seed_corrupted',
          message: 'تعذّر التحقق من سلامة بيانات المصحف المدمجة.',
        );
        const err = Err<void>(failure);
        completer.complete(err);
        return err;
      }

      await _db.transaction(() async {
        // Only clear Quran text tables if re-seeding; preserve bookmarks if schema matched.
        final preserveBookmarks = existingSurahs == QuranConstants.totalSurahs;
        if (!preserveBookmarks) {
          await _db.delete(_db.ayahBookmarks).go();
          await _db.delete(_db.tafsirEntries).go();
        }

        await _db.delete(_db.ayahs).go();
        if (!preserveBookmarks) {
          await _db.delete(_db.surahs).go();
        }

        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(
            _db.surahs,
            parsed.surahs.map(
              (s) => SurahsCompanion.insert(
                id: Value(s.id),
                nameAr: s.nameAr,
                nameTranslit: s.nameTranslit,
                revelationType: s.revelationType,
                ayahCount: s.ayahCount,
                startPage: s.startPage,
              ),
            ),
          );
          batch.insertAll(
            _db.ayahs,
            parsed.ayahs.map(
              (a) => AyahsCompanion.insert(
                surahId: a.surahId,
                ayahNumber: a.ayahNumber,
                pageNumber: a.pageNumber,
                juzNumber: a.juzNumber,
                hizbQuarter: a.hizbQuarter,
                isSajdah: Value(a.isSajdah),
                textUthmani: a.textUthmani,
                textSimpleClean: Value(a.textSimpleClean),
                textNormalized: a.textNormalized,
              ),
            ),
          );
        });
      });

      // Build/rebuild outside the data transaction using FTS5 -> FTS4 -> LIKE fallback.
      await _db.ensureQuranSearchIndex(rebuild: true);

      const ok = Success<void>(null);
      completer.complete(ok);
      return ok;
    } on Object catch (error, stackTrace) {
      final topTrace = stackTrace.toString().split('\n').take(6).join('\n');
      final cause = topTrace.isEmpty ? error : '$error\n$topTrace';
      final err = Err<void>(
        StorageFailure(
          code: 'quran_seed_failed',
          message: 'تعذّر تهيئة بيانات القرآن الكريم محلياً.',
          cause: cause,
        ),
      );
      completer.complete(err);
      return err;
    } finally {
      _seedingCompleter = null;
    }
  }

  @override
  Future<Result<QuranIntegrityStats>> getIntegrityStats() async {
    try {
      final row = await _db.customSelect('''
        SELECT
          (SELECT COUNT(*) FROM surahs) AS surah_count,
          COUNT(*) AS ayah_count,
          COUNT(DISTINCT page_number) AS page_count,
          COUNT(DISTINCT juz_number) AS juz_count,
          COUNT(DISTINCT ((hizb_quarter - 1) / 4) + 1) AS hizb_count,
          SUM(CASE WHEN is_sajdah = 1 THEN 1 ELSE 0 END) AS sajdah_count
        FROM ayahs;
      ''').getSingle();

      return Success<QuranIntegrityStats>(
        QuranIntegrityStats(
          surahCount: row.read<int>('surah_count'),
          ayahCount: row.read<int>('ayah_count'),
          pageCount: row.read<int>('page_count'),
          juzCount: row.read<int>('juz_count'),
          hizbCount: row.read<int>('hizb_count'),
          sajdahCount: row.readNullable<int>('sajdah_count') ?? 0,
        ),
      );
    } on Object catch (error) {
      return Err<QuranIntegrityStats>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<SurahInfo>>> getSurahs() async {
    try {
      final rows = await (_db.select(
        _db.surahs,
      )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
      return Success<List<SurahInfo>>(
        rows
            .map(
              (r) => SurahInfo(
                id: r.id,
                nameAr: r.nameAr,
                nameTranslit: r.nameTranslit,
                revelationType: r.revelationType,
                ayahCount: r.ayahCount,
                startPage: r.startPage,
              ),
            )
            .toList(growable: false),
      );
    } on Object catch (error) {
      return Err<List<SurahInfo>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<MushafPageData>> getPage(int pageNumber) async {
    try {
      final clampedPage = pageNumber.clamp(1, QuranConstants.totalPages);
      final rows = await _db
          .customSelect(
            '''
        SELECT
          a.id, a.surah_id, a.ayah_number, a.page_number, a.juz_number,
          a.hizb_quarter, a.is_sajdah, a.text_uthmani, a.text_simple_clean,
          s.name_ar, s.name_translit, s.revelation_type, s.ayah_count, s.start_page
        FROM ayahs a
        JOIN surahs s ON s.id = a.surah_id
        WHERE a.page_number = ?
        ORDER BY a.surah_id ASC, a.ayah_number ASC;
        ''',
            variables: [Variable<int>(clampedPage)],
          )
          .get();

      if (rows.isEmpty) {
        return const Err<MushafPageData>(
          StorageFailure(
            code: 'quran_page_missing',
            message: 'تعذّر العثور على آيات هذه الصفحة.',
          ),
        );
      }

      final surahHeaders = <int, SurahInfo>{};
      final ayahs = <AyahEntry>[];

      for (final row in rows) {
        final surahId = row.read<int>('surah_id');
        final ayahNumber = row.read<int>('ayah_number');
        final nameAr = row.read<String>('name_ar');
        if (ayahNumber == 1) {
          surahHeaders[surahId] = SurahInfo(
            id: surahId,
            nameAr: nameAr,
            nameTranslit: row.read<String>('name_translit'),
            revelationType: row.read<String>('revelation_type'),
            ayahCount: row.read<int>('ayah_count'),
            startPage: row.read<int>('start_page'),
          );
        }
        ayahs.add(
          AyahEntry(
            id: row.read<int>('id'),
            surahId: surahId,
            surahNameAr: nameAr,
            ayahNumber: ayahNumber,
            pageNumber: row.read<int>('page_number'),
            juzNumber: row.read<int>('juz_number'),
            hizbQuarter: row.read<int>('hizb_quarter'),
            isSajdah: row.read<int>('is_sajdah') == 1,
            textUthmani: row.read<String>('text_uthmani'),
            textSimpleClean: row.read<String>('text_simple_clean'),
          ),
        );
      }

      final first = ayahs.first;
      return Success<MushafPageData>(
        MushafPageData(
          pageNumber: clampedPage,
          juzNumber: first.juzNumber,
          hizbNumber: first.hizbNumber,
          surahHeaders: Map<int, SurahInfo>.unmodifiable(surahHeaders),
          ayahs: List<AyahEntry>.unmodifiable(ayahs),
        ),
      );
    } on Object catch (error) {
      return Err<MushafPageData>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<AyahEntry>>> getSurahAyahs(int surahId) async {
    try {
      final rows = await _db
          .customSelect(
            '''
        SELECT
          a.id, a.surah_id, a.ayah_number, a.page_number, a.juz_number,
          a.hizb_quarter, a.is_sajdah, a.text_uthmani, a.text_simple_clean,
          s.name_ar
        FROM ayahs a
        JOIN surahs s ON s.id = a.surah_id
        WHERE a.surah_id = ?
        ORDER BY a.ayah_number ASC;
        ''',
            variables: [Variable<int>(surahId)],
          )
          .get();

      final ayahs = rows
          .map(
            (row) => AyahEntry(
              id: row.read<int>('id'),
              surahId: row.read<int>('surah_id'),
              surahNameAr: row.read<String>('name_ar'),
              ayahNumber: row.read<int>('ayah_number'),
              pageNumber: row.read<int>('page_number'),
              juzNumber: row.read<int>('juz_number'),
              hizbQuarter: row.read<int>('hizb_quarter'),
              isSajdah: row.read<int>('is_sajdah') == 1,
              textUthmani: row.read<String>('text_uthmani'),
              textSimpleClean: row.read<String>('text_simple_clean'),
            ),
          )
          .toList(growable: false);

      return Success<List<AyahEntry>>(ayahs);
    } on Object catch (error) {
      return Err<List<AyahEntry>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<JuzSummary>>> getJuzList() async {
    try {
      final rows = await _db.customSelect('''
        SELECT
          a.juz_number,
          a.page_number,
          a.surah_id,
          s.name_ar,
          a.ayah_number
        FROM ayahs a
        JOIN surahs s ON s.id = a.surah_id
        INNER JOIN (
          SELECT juz_number, MIN(id) AS first_id
          FROM ayahs
          GROUP BY juz_number
        ) g ON a.id = g.first_id
        ORDER BY a.juz_number ASC;
      ''').get();

      return Success<List<JuzSummary>>(
        rows
            .map(
              (r) => JuzSummary(
                juzNumber: r.read<int>('juz_number'),
                startPage: r.read<int>('page_number'),
                startSurahId: r.read<int>('surah_id'),
                startSurahNameAr: r.read<String>('name_ar'),
                startAyahNumber: r.read<int>('ayah_number'),
              ),
            )
            .toList(growable: false),
      );
    } on Object catch (error) {
      return Err<List<JuzSummary>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<HizbSummary>>> getHizbList() async {
    try {
      final rows = await _db.customSelect('''
        SELECT
          ((a.hizb_quarter - 1) / 4) + 1 AS hizb_number,
          a.juz_number,
          a.page_number,
          a.surah_id,
          s.name_ar,
          a.ayah_number
        FROM ayahs a
        JOIN surahs s ON s.id = a.surah_id
        INNER JOIN (
          SELECT ((hizb_quarter - 1) / 4) + 1 AS hizb_num, MIN(id) AS first_id
          FROM ayahs
          GROUP BY hizb_num
        ) g ON a.id = g.first_id
        ORDER BY hizb_number ASC;
      ''').get();

      return Success<List<HizbSummary>>(
        rows
            .map(
              (r) => HizbSummary(
                hizbNumber: r.read<int>('hizb_number'),
                juzNumber: r.read<int>('juz_number'),
                startPage: r.read<int>('page_number'),
                startSurahId: r.read<int>('surah_id'),
                startSurahNameAr: r.read<String>('name_ar'),
                startAyahNumber: r.read<int>('ayah_number'),
              ),
            )
            .toList(growable: false),
      );
    } on Object catch (error) {
      return Err<List<HizbSummary>>(StorageFailure(cause: error));
    }
  }

  /// Normalizes and extracts safe Arabic/numeric search tokens shared across
  /// FTS5, FTS4, and indexed `LIKE` fallback search modes.
  static List<String> extractNormalizedTokens(String rawInput) {
    final normalized = ArabicNormalizer.normalizeForSearch(rawInput);
    if (normalized.isEmpty) {
      return const <String>[];
    }
    final cleaned = normalized
        .replaceAll(RegExp(r'[^\u0621-\u064A0-9\s]'), ' ')
        .trim();
    if (cleaned.isEmpty) {
      return const <String>[];
    }
    return cleaned
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
  }

  /// Builds a safe FTS5 MATCH expression over normalized Arabic tokens.
  static String buildFtsQuery(String rawInput) {
    final tokens = extractNormalizedTokens(rawInput);
    return tokens.map((token) => '"$token"*').join(' ');
  }

  /// Builds a safe FTS4 MATCH expression over normalized Arabic tokens.
  ///
  /// Uses unquoted prefix tokens because older Android SQLite FTS4 builds can
  /// reject quoted prefix syntax (`"word"*`).
  static String buildFts4Query(String rawInput) {
    final tokens = extractNormalizedTokens(rawInput);
    return tokens.map((token) => '$token*').join(' ');
  }

  QuranSearchHit _mapSearchRow(QueryRow r) {
    return QuranSearchHit(
      surahId: r.read<int>('surah_id'),
      surahNameAr: r.read<String>('name_ar'),
      ayahNumber: r.read<int>('ayah_number'),
      pageNumber: r.read<int>('page_number'),
      juzNumber: r.read<int>('juz_number'),
      textUthmani: r.read<String>('text_uthmani'),
      textSimpleClean: r.read<String>('text_simple_clean'),
    );
  }

  Future<List<QuranSearchHit>> _searchAyahsWithLike(List<String> tokens) async {
    final whereClauses = List<String>.filled(
      tokens.length,
      'a.text_normalized LIKE ?',
    ).join(' AND ');
    final variables = tokens
        .map((token) => Variable<String>('%$token%'))
        .toList(growable: false);

    final rows = await _db.customSelect('''
      SELECT
        a.surah_id,
        s.name_ar,
        a.ayah_number,
        a.page_number,
        a.juz_number,
        a.text_uthmani,
        a.text_simple_clean
      FROM ayahs a
      JOIN surahs s ON s.id = a.surah_id
      WHERE $whereClauses
      ORDER BY a.surah_id ASC, a.ayah_number ASC
      LIMIT 120;
      ''', variables: variables).get();

    return rows.map(_mapSearchRow).toList(growable: false);
  }

  @override
  Future<Result<List<QuranSearchHit>>> searchAyahs(String query) async {
    try {
      final tokens = extractNormalizedTokens(query);
      if (tokens.isEmpty) {
        return const Success<List<QuranSearchHit>>(<QuranSearchHit>[]);
      }

      final mode = _db.searchIndexMode;
      if (mode == QuranSearchIndexMode.likeFallback) {
        final hits = await _searchAyahsWithLike(tokens);
        return Success<List<QuranSearchHit>>(hits);
      }

      final ftsQuery = mode == QuranSearchIndexMode.fts5
          ? buildFtsQuery(query)
          : buildFts4Query(query);

      try {
        final rows = await _db
            .customSelect(
              '''
          SELECT
            a.surah_id,
            s.name_ar,
            a.ayah_number,
            a.page_number,
            a.juz_number,
            a.text_uthmani,
            a.text_simple_clean
          FROM ayahs_fts f
          JOIN ayahs a ON a.id = f.rowid
          JOIN surahs s ON s.id = a.surah_id
          WHERE ayahs_fts MATCH ?
          ORDER BY a.surah_id ASC, a.ayah_number ASC
          LIMIT 120;
          ''',
              variables: [Variable<String>(ftsQuery)],
            )
            .get();

        final hits = rows.map(_mapSearchRow).toList(growable: false);
        return Success<List<QuranSearchHit>>(hits);
      } on Object {
        // Degrade transparently to indexed LIKE search if virtual table fails.
        _db.markSearchFallback();
        final hits = await _searchAyahsWithLike(tokens);
        return Success<List<QuranSearchHit>>(hits);
      }
    } on Object catch (error, stackTrace) {
      final topTrace = stackTrace.toString().split('\n').take(6).join('\n');
      return Err<List<QuranSearchHit>>(
        StorageFailure(
          code: 'quran_search_failed',
          message: 'تعذّر تنفيذ البحث في الآيات حالياً.',
          cause: topTrace.isEmpty ? error : '$error\n$topTrace',
        ),
      );
    }
  }

  @override
  Stream<List<QuranBookmark>> watchBookmarks() {
    final query = _db.customSelect(
      '''
      SELECT
        b.id,
        b.surah_id,
        s.name_ar,
        b.ayah_number,
        b.page_number,
        b.color_hex,
        b.note,
        a.text_uthmani,
        b.created_at
      FROM ayah_bookmarks b
      JOIN surahs s ON s.id = b.surah_id
      JOIN ayahs a ON a.surah_id = b.surah_id AND a.ayah_number = b.ayah_number
      ORDER BY b.created_at DESC, b.id DESC;
      ''',
      readsFrom: {_db.ayahBookmarks, _db.surahs, _db.ayahs},
    );

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => QuranBookmark(
              id: r.read<int>('id'),
              surahId: r.read<int>('surah_id'),
              surahNameAr: r.read<String>('name_ar'),
              ayahNumber: r.read<int>('ayah_number'),
              pageNumber: r.read<int>('page_number'),
              colorHex: r.read<int>('color_hex'),
              note: r.read<String>('note'),
              textUthmani: r.read<String>('text_uthmani'),
              createdAt: r.read<DateTime>('created_at'),
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<Result<void>> saveBookmark({
    required int surahId,
    required int ayahNumber,
    required int pageNumber,
    required int colorHex,
    String note = '',
  }) async {
    try {
      await _db
          .into(_db.ayahBookmarks)
          .insert(
            AyahBookmarksCompanion.insert(
              surahId: surahId,
              ayahNumber: ayahNumber,
              pageNumber: pageNumber,
              colorHex: Value(colorHex),
              note: Value(note.trim()),
            ),
            onConflict: DoUpdate(
              (old) => AyahBookmarksCompanion(
                colorHex: Value(colorHex),
                note: Value(note.trim()),
                pageNumber: Value(pageNumber),
              ),
              target: [_db.ayahBookmarks.surahId, _db.ayahBookmarks.ayahNumber],
            ),
          );
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        StorageFailure(message: 'تعذّر حفظ العلامة المرجعية.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> deleteBookmark(int bookmarkId) async {
    try {
      await (_db.delete(
        _db.ayahBookmarks,
      )..where((t) => t.id.equals(bookmarkId))).go();
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        StorageFailure(message: 'تعذّر حذف العلامة المرجعية.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> deleteBookmarkByAyah({
    required int surahId,
    required int ayahNumber,
  }) async {
    try {
      await (_db.delete(_db.ayahBookmarks)..where(
            (t) => t.surahId.equals(surahId) & t.ayahNumber.equals(ayahNumber),
          ))
          .go();
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        StorageFailure(message: 'تعذّر حذف العلامة المرجعية.', cause: error),
      );
    }
  }
}
