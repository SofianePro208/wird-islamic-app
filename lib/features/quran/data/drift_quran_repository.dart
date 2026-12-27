import 'dart:async';
import 'dart:convert';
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

List<int>? _decodeHafsRef(String? raw) {
  if (raw == null || raw.isEmpty || raw == '[]') {
    return null;
  }
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      final list = decoded
          .whereType<num>()
          .map((e) => e.toInt())
          .where((v) => v > 0)
          .toList(growable: false);
      return list.isEmpty ? null : list;
    }
  } on Object {
    return null;
  }
  return null;
}

/// Offline Drift + SQLite implementation of [QuranRepository] supporting both
/// Hafs (Tanzil Uthmani v1.1, 6,236 ayahs) and Warsh (KFGQPC v10, 6,214 ayahs).
final class DriftQuranRepository implements QuranRepository {
  DriftQuranRepository({required this._db, AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AppDatabase _db;
  final AssetBundle _assetBundle;

  static const String seedAssetPath = 'assets/data/quran_seed.json';
  static const String warshSeedAssetPath = 'assets/data/quran_warsh.json';
  Completer<Result<void>>? _seedingCompleter;
  Completer<Result<void>>? _warshSeedingCompleter;

  String _ayahTableFor(QuranRiwayah riwayah) =>
      riwayah == QuranRiwayah.warsh ? 'warsh_ayahs' : 'ayahs';

  String _ftsTableFor(QuranRiwayah riwayah) =>
      riwayah == QuranRiwayah.warsh ? 'warsh_ayahs_fts' : 'ayahs_fts';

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
  Future<Result<void>> ensureWarshSeeded() async {
    final inFlight = _warshSeedingCompleter;
    if (inFlight != null) {
      return inFlight.future;
    }

    final completer = Completer<Result<void>>();
    _warshSeedingCompleter = completer;

    try {
      // Surahs table must exist first because warsh_ayahs references surahs(id).
      final hafsReady = await ensureSeeded();
      if (hafsReady.isFailure) {
        completer.complete(hafsReady);
        return hafsReady;
      }

      final countRow = await _db
          .customSelect('SELECT COUNT(*) AS cnt FROM warsh_ayahs;')
          .getSingle();
      if (countRow.read<int>('cnt') == QuranConstants.totalWarshAyahs) {
        const ok = Success<void>(null);
        completer.complete(ok);
        return ok;
      }

      final byteData = await _assetBundle.load(warshSeedAssetPath);
      final rawBytes = Uint8List.fromList(
        byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        ),
      );

      final parsed = await _parseInIsolate(rawBytes);

      if (parsed.surahs.length != QuranConstants.totalSurahs ||
          parsed.ayahs.length != QuranConstants.totalWarshAyahs) {
        const err = Err<void>(
          StorageFailure(
            code: 'warsh_seed_corrupted',
            message: 'تعذّر التحقق من سلامة بيانات مصحف ورش المدمجة.',
          ),
        );
        completer.complete(err);
        return err;
      }

      await _db.transaction(() async {
        await _db.delete(_db.warshAyahs).go();
        await _db.batch((batch) {
          batch.insertAll(
            _db.warshAyahs,
            parsed.ayahs.map(
              (a) => WarshAyahsCompanion.insert(
                surahId: a.surahId,
                ayahNumber: a.ayahNumber,
                pageNumber: a.pageNumber,
                juzNumber: a.juzNumber,
                hizbQuarter: a.hizbQuarter,
                isSajdah: Value(a.isSajdah),
                textUthmani: a.textUthmani,
                textSimpleClean: Value(a.textSimpleClean),
                textNormalized: a.textNormalized,
                hafsRefJson: Value(a.hafsRefJson),
              ),
            ),
          );
        });
      });

      await _db.ensureWarshSearchIndex(rebuild: true);

      const ok = Success<void>(null);
      completer.complete(ok);
      return ok;
    } on Object catch (error, stackTrace) {
      final topTrace = stackTrace.toString().split('\n').take(6).join('\n');
      final cause = topTrace.isEmpty ? error : '$error\n$topTrace';
      final err = Err<void>(
        StorageFailure(
          code: 'warsh_seed_failed',
          message: 'تعذّر تهيئة بيانات رواية ورش عن نافع محلياً.',
          cause: cause,
        ),
      );
      completer.complete(err);
      return err;
    } finally {
      _warshSeedingCompleter = null;
    }
  }

  @override
  Future<Result<QuranIntegrityStats>> getIntegrityStats({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final table = _ayahTableFor(riwayah);
      final row = await _db.customSelect('''
        SELECT
          (SELECT COUNT(*) FROM surahs) AS surah_count,
          COUNT(*) AS ayah_count,
          COUNT(DISTINCT page_number) AS page_count,
          COUNT(DISTINCT juz_number) AS juz_count,
          COUNT(DISTINCT ((hizb_quarter - 1) / 4) + 1) AS hizb_count,
          SUM(CASE WHEN is_sajdah = 1 THEN 1 ELSE 0 END) AS sajdah_count
        FROM $table;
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
  Future<Result<List<SurahInfo>>> getSurahs({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      if (riwayah == QuranRiwayah.warsh) {
        final rows = await _db.customSelect('''
          SELECT
            s.id,
            s.name_ar,
            s.name_translit,
            s.revelation_type,
            COUNT(w.id) AS ayah_count,
            MIN(w.page_number) AS start_page
          FROM surahs s
          JOIN warsh_ayahs w ON w.surah_id = s.id
          GROUP BY s.id, s.name_ar, s.name_translit, s.revelation_type
          ORDER BY s.id ASC;
        ''').get();
        return Success<List<SurahInfo>>(
          rows
              .map(
                (r) => SurahInfo(
                  id: r.read<int>('id'),
                  nameAr: r.read<String>('name_ar'),
                  nameTranslit: r.read<String>('name_translit'),
                  revelationType: r.read<String>('revelation_type'),
                  ayahCount: r.read<int>('ayah_count'),
                  startPage: r.read<int>('start_page'),
                ),
              )
              .toList(growable: false),
        );
      }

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
  Future<Result<MushafPageData>> getPage(
    int pageNumber, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final clampedPage = pageNumber.clamp(1, QuranConstants.totalPages);
      final isWarsh = riwayah == QuranRiwayah.warsh;
      final table = _ayahTableFor(riwayah);
      final extraCol = isWarsh ? ', a.hafs_ref_json' : '';
      final countExpr = isWarsh
          ? '(SELECT COUNT(*) FROM warsh_ayahs wc WHERE wc.surah_id = a.surah_id)'
          : 's.ayah_count';
      final startPageExpr = isWarsh
          ? '(SELECT MIN(wp.page_number) FROM warsh_ayahs wp WHERE wp.surah_id = a.surah_id)'
          : 's.start_page';

      final rows = await _db
          .customSelect(
            '''
        SELECT
          a.id, a.surah_id, a.ayah_number, a.page_number, a.juz_number,
          a.hizb_quarter, a.is_sajdah, a.text_uthmani, a.text_simple_clean$extraCol,
          s.name_ar, s.name_translit, s.revelation_type,
          $countExpr AS ayah_count,
          $startPageExpr AS start_page
        FROM $table a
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
            riwayah: riwayah,
            hafsRefAyahs: isWarsh
                ? _decodeHafsRef(row.readNullable<String>('hafs_ref_json'))
                : null,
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
  Future<Result<List<AyahEntry>>> getSurahAyahs(
    int surahId, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final isWarsh = riwayah == QuranRiwayah.warsh;
      final table = _ayahTableFor(riwayah);
      final extraCol = isWarsh ? ', a.hafs_ref_json' : '';
      final rows = await _db
          .customSelect(
            '''
        SELECT
          a.id, a.surah_id, a.ayah_number, a.page_number, a.juz_number,
          a.hizb_quarter, a.is_sajdah, a.text_uthmani, a.text_simple_clean$extraCol,
          s.name_ar
        FROM $table a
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
              riwayah: riwayah,
              hafsRefAyahs: isWarsh
                  ? _decodeHafsRef(row.readNullable<String>('hafs_ref_json'))
                  : null,
            ),
          )
          .toList(growable: false);

      return Success<List<AyahEntry>>(ayahs);
    } on Object catch (error) {
      return Err<List<AyahEntry>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<JuzSummary>>> getJuzList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final table = _ayahTableFor(riwayah);
      final rows = await _db.customSelect('''
        SELECT
          a.juz_number,
          a.page_number,
          a.surah_id,
          s.name_ar,
          a.ayah_number
        FROM $table a
        JOIN surahs s ON s.id = a.surah_id
        INNER JOIN (
          SELECT juz_number, MIN(id) AS first_id
          FROM $table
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
  Future<Result<List<HizbSummary>>> getHizbList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final table = _ayahTableFor(riwayah);
      final rows = await _db.customSelect('''
        SELECT
          ((a.hizb_quarter - 1) / 4) + 1 AS hizb_number,
          a.juz_number,
          a.page_number,
          a.surah_id,
          s.name_ar,
          a.ayah_number
        FROM $table a
        JOIN surahs s ON s.id = a.surah_id
        INNER JOIN (
          SELECT ((hizb_quarter - 1) / 4) + 1 AS hizb_num, MIN(id) AS first_id
          FROM $table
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

  @override
  Future<Result<List<HizbQuarterSummary>>> getHizbQuarterList({
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final table = _ayahTableFor(riwayah);
      final rows = await _db.customSelect('''
        SELECT
          a.hizb_quarter,
          ((a.hizb_quarter - 1) / 4) + 1 AS hizb_number,
          a.juz_number,
          a.page_number,
          a.surah_id,
          s.name_ar,
          a.ayah_number
        FROM $table a
        JOIN surahs s ON s.id = a.surah_id
        INNER JOIN (
          SELECT hizb_quarter, MIN(id) AS first_id
          FROM $table
          GROUP BY hizb_quarter
        ) g ON a.id = g.first_id
        ORDER BY a.hizb_quarter ASC;
      ''').get();

      return Success<List<HizbQuarterSummary>>(
        rows
            .map(
              (r) => HizbQuarterSummary(
                quarterNumber: r.read<int>('hizb_quarter'),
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
      return Err<List<HizbQuarterSummary>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<AyahEntry>> getAyahLocation({
    required int surahId,
    required int ayahNumber,
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final isWarsh = riwayah == QuranRiwayah.warsh;
      final table = _ayahTableFor(riwayah);
      final extraCol = isWarsh ? ', a.hafs_ref_json' : '';
      final rows = await _db
          .customSelect(
            '''
        SELECT
          a.id, a.surah_id, a.ayah_number, a.page_number, a.juz_number,
          a.hizb_quarter, a.is_sajdah, a.text_uthmani, a.text_simple_clean$extraCol,
          s.name_ar
        FROM $table a
        JOIN surahs s ON s.id = a.surah_id
        WHERE a.surah_id = ? AND a.ayah_number = ?
        LIMIT 1;
        ''',
            variables: [Variable<int>(surahId), Variable<int>(ayahNumber)],
          )
          .get();

      if (rows.isEmpty) {
        return const Err<AyahEntry>(
          StorageFailure(
            code: 'quran_ayah_missing',
            message: 'رقم الآية غير موجود في هذه السورة.',
          ),
        );
      }
      final row = rows.first;
      return Success<AyahEntry>(
        AyahEntry(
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
          riwayah: riwayah,
          hafsRefAyahs: isWarsh
              ? _decodeHafsRef(row.readNullable<String>('hafs_ref_json'))
              : null,
        ),
      );
    } on Object catch (error) {
      return Err<AyahEntry>(StorageFailure(cause: error));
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
  static String buildFts4Query(String rawInput) {
    final tokens = extractNormalizedTokens(rawInput);
    return tokens.map((token) => '$token*').join(' ');
  }

  QuranSearchHit _mapSearchRow(QueryRow r, QuranRiwayah riwayah) {
    return QuranSearchHit(
      surahId: r.read<int>('surah_id'),
      surahNameAr: r.read<String>('name_ar'),
      ayahNumber: r.read<int>('ayah_number'),
      pageNumber: r.read<int>('page_number'),
      juzNumber: r.read<int>('juz_number'),
      textUthmani: r.read<String>('text_uthmani'),
      textSimpleClean: r.read<String>('text_simple_clean'),
      riwayah: riwayah,
    );
  }

  Future<List<QuranSearchHit>> _searchAyahsWithLike(
    List<String> tokens,
    QuranRiwayah riwayah,
  ) async {
    final table = _ayahTableFor(riwayah);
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
      FROM $table a
      JOIN surahs s ON s.id = a.surah_id
      WHERE $whereClauses
      ORDER BY a.surah_id ASC, a.ayah_number ASC
      LIMIT 120;
      ''', variables: variables).get();

    return rows.map((r) => _mapSearchRow(r, riwayah)).toList(growable: false);
  }

  @override
  Future<Result<List<QuranSearchHit>>> searchAyahs(
    String query, {
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      final tokens = extractNormalizedTokens(query);
      if (tokens.isEmpty) {
        return const Success<List<QuranSearchHit>>(<QuranSearchHit>[]);
      }

      final isWarsh = riwayah == QuranRiwayah.warsh;
      final mode = isWarsh ? _db.warshSearchIndexMode : _db.searchIndexMode;
      if (mode == QuranSearchIndexMode.likeFallback) {
        final hits = await _searchAyahsWithLike(tokens, riwayah);
        return Success<List<QuranSearchHit>>(hits);
      }

      final table = _ayahTableFor(riwayah);
      final ftsTable = _ftsTableFor(riwayah);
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
          FROM $ftsTable f
          JOIN $table a ON a.id = f.rowid
          JOIN surahs s ON s.id = a.surah_id
          WHERE $ftsTable MATCH ?
          ORDER BY a.surah_id ASC, a.ayah_number ASC
          LIMIT 120;
          ''',
              variables: [Variable<String>(ftsQuery)],
            )
            .get();

        final hits = rows
            .map((r) => _mapSearchRow(r, riwayah))
            .toList(growable: false);
        return Success<List<QuranSearchHit>>(hits);
      } on Object {
        if (isWarsh) {
          _db.markWarshSearchFallback();
        } else {
          _db.markSearchFallback();
        }
        final hits = await _searchAyahsWithLike(tokens, riwayah);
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
        b.riwayah,
        b.surah_id,
        s.name_ar,
        b.ayah_number,
        b.page_number,
        b.color_hex,
        b.note,
        CASE
          WHEN b.riwayah = 'warsh' AND w.text_uthmani IS NOT NULL THEN w.text_uthmani
          ELSE COALESCE(a.text_uthmani, '')
        END AS text_uthmani,
        b.created_at
      FROM ayah_bookmarks b
      JOIN surahs s ON s.id = b.surah_id
      LEFT JOIN ayahs a
        ON b.riwayah = 'hafs'
        AND a.surah_id = b.surah_id
        AND a.ayah_number = b.ayah_number
      LEFT JOIN warsh_ayahs w
        ON b.riwayah = 'warsh'
        AND w.surah_id = b.surah_id
        AND w.ayah_number = b.ayah_number
      ORDER BY b.created_at DESC, b.id DESC;
      ''',
      readsFrom: {_db.ayahBookmarks, _db.surahs, _db.ayahs, _db.warshAyahs},
    );

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => QuranBookmark(
              id: r.read<int>('id'),
              riwayah: QuranRiwayah.fromKey(r.read<String>('riwayah')),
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
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      await _db
          .into(_db.ayahBookmarks)
          .insert(
            AyahBookmarksCompanion.insert(
              riwayah: Value(riwayah.name),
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
              target: [
                _db.ayahBookmarks.riwayah,
                _db.ayahBookmarks.surahId,
                _db.ayahBookmarks.ayahNumber,
              ],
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
    QuranRiwayah riwayah = QuranRiwayah.hafs,
  }) async {
    try {
      await (_db.delete(_db.ayahBookmarks)..where(
            (t) =>
                t.riwayah.equals(riwayah.name) &
                t.surahId.equals(surahId) &
                t.ayahNumber.equals(ayahNumber),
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
