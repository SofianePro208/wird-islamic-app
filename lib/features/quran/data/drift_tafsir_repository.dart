import 'dart:async';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';
import '../domain/quran_entities.dart';
import '../domain/tafsir_entities.dart';
import '../domain/tafsir_repository.dart';
import 'tafsir_seed_parser.dart';

/// Top-level isolate runner keeping repository state out of `Isolate.run`.
Future<List<ParsedTafsirRow>> _parseTafsirInIsolate(Uint8List rawBytes) {
  return Isolate.run(() => parseTafsirSeedBytes(rawBytes));
}

/// Drift-backed offline-first repository serving bundled Al-Muyassar (6,236
/// ayahs) and downloading additional Arabic tafsirs atomically from jsDelivr.
final class DriftTafsirRepository implements TafsirRepository {
  DriftTafsirRepository({
    required this._db,
    required this._dioClient,
    AssetBundle? assetBundle,
  }) : _assetBundle = assetBundle ?? rootBundle;

  final AppDatabase _db;
  final DioClient _dioClient;
  final AssetBundle _assetBundle;

  static const String muyassarAssetPath = 'assets/data/tafsir_muyassar.json';
  Completer<Result<void>>? _seedingCompleter;

  @override
  Future<Result<void>> ensureMuyassarSeeded() async {
    final inFlight = _seedingCompleter;
    if (inFlight != null) {
      return inFlight.future;
    }
    final completer = Completer<Result<void>>();
    _seedingCompleter = completer;

    try {
      final countRes = await getEntryCount(TafsirEdition.muyassar.slug);
      final count = countRes.valueOrNull ?? 0;
      if (count == QuranConstants.totalAyahs) {
        const ok = Success<void>(null);
        completer.complete(ok);
        return ok;
      }

      final byteData = await _assetBundle.load(muyassarAssetPath);
      final rawBytes = Uint8List.fromList(
        byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        ),
      );
      final parsed = await _parseTafsirInIsolate(rawBytes);
      if (parsed.length != QuranConstants.totalAyahs) {
        const err = Err<void>(
          StorageFailure(
            code: 'tafsir_seed_corrupted',
            message: 'بيانات التفسير الميسّر المدمجة غير مكتملة.',
          ),
        );
        completer.complete(err);
        return err;
      }

      await _db.transaction(() async {
        await (_db.delete(_db.tafsirEntries)
              ..where((t) => t.editionSlug.equals(TafsirEdition.muyassar.slug)))
            .go();
        await _db.batch((batch) {
          batch.insertAll(
            _db.tafsirEntries,
            parsed.map(
              (row) => TafsirEntriesCompanion.insert(
                editionSlug: TafsirEdition.muyassar.slug,
                surahId: row.surahId,
                ayahNumber: row.ayahNumber,
                content: row.content,
              ),
            ),
          );
        });
      });

      const ok = Success<void>(null);
      completer.complete(ok);
      return ok;
    } on Object catch (error) {
      final err = Err<void>(
        StorageFailure(
          code: 'tafsir_seed_failed',
          message: 'تعذّر تهيئة التفسير الميسّر محلياً.',
          cause: error,
        ),
      );
      completer.complete(err);
      return err;
    } finally {
      _seedingCompleter = null;
    }
  }

  @override
  Future<Result<int>> getEntryCount(String editionSlug) async {
    try {
      final row = await _db
          .customSelect(
            'SELECT COUNT(*) AS cnt FROM tafsir_entries WHERE edition_slug = ?;',
            variables: [Variable<String>(editionSlug)],
          )
          .getSingle();
      return Success<int>(row.read<int>('cnt'));
    } on Object catch (error) {
      return Err<int>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<List<TafsirEditionStatus>>> getEditionStatuses() async {
    try {
      final rows = await _db
          .customSelect(
            'SELECT edition_slug, COUNT(*) AS cnt '
            'FROM tafsir_entries GROUP BY edition_slug;',
          )
          .get();
      final counts = <String, int>{
        for (final r in rows)
          r.read<String>('edition_slug'): r.read<int>('cnt'),
      };
      final list = TafsirEdition.catalog
          .map((edition) {
            final cnt = counts[edition.slug] ?? 0;
            return TafsirEditionStatus(
              edition: edition,
              cachedAyahCount: cnt,
              isComplete: cnt >= QuranConstants.totalAyahs,
            );
          })
          .toList(growable: false);
      return Success<List<TafsirEditionStatus>>(list);
    } on Object catch (error) {
      return Err<List<TafsirEditionStatus>>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<TafsirVerse>> getVerseTafsir({
    required String editionSlug,
    required int surahId,
    required int ayahNumber,
  }) async {
    try {
      if (editionSlug == TafsirEdition.muyassar.slug) {
        final seeded = await ensureMuyassarSeeded();
        if (seeded.isFailure) {
          return Err<TafsirVerse>(seeded.failureOrNull!);
        }
      }

      final row =
          await (_db.select(_db.tafsirEntries)..where(
                (t) =>
                    t.editionSlug.equals(editionSlug) &
                    t.surahId.equals(surahId) &
                    t.ayahNumber.equals(ayahNumber),
              ))
              .getSingleOrNull();

      if (row == null) {
        return const Err<TafsirVerse>(
          StorageFailure(
            code: 'tafsir_not_downloaded',
            message: 'هذا التفسير غير محمّل بعد. يمكنك تحميله من إدارة التفاسير أو التبديل إلى التفسير الميسّر.',
          ),
        );
      }

      return Success<TafsirVerse>(
        TafsirVerse(
          edition: TafsirEdition.bySlug(editionSlug),
          surahId: surahId,
          ayahNumber: ayahNumber,
          text: row.content,
        ),
      );
    } on Object catch (error) {
      return Err<TafsirVerse>(StorageFailure(cause: error));
    }
  }

  @override
  Future<Result<void>> downloadEdition({
    required TafsirEdition edition,
    required void Function(double progress, int completedSurahs) onProgress,
    CancelToken? cancelToken,
  }) async {
    if (edition.isBundledOffline || edition.remoteSlug == null) {
      return ensureMuyassarSeeded();
    }

    final connected = await _dioClient.hasNetworkConnection();
    if (!connected) {
      return const Err<void>(NetworkFailure.noConnection());
    }

    final staging = <TafsirEntriesCompanion>[];
    var completed = 0;

    try {
      const batchSize = 4;
      for (
        var start = 1;
        start <= QuranConstants.totalSurahs;
        start += batchSize
      ) {
        if (cancelToken?.isCancelled == true) {
          return const Err<void>(
            NetworkFailure(
              code: 'network_cancelled',
              message: 'تم إلغاء تحميل التفسير.',
            ),
          );
        }
        final end = (start + batchSize - 1).clamp(
          1,
          QuranConstants.totalSurahs,
        );
        final futures = <Future<List<TafsirEntriesCompanion>>>[
          for (var surah = start; surah <= end; surah++)
            _fetchSurahEntries(edition, surah, cancelToken),
        ];
        final results = await Future.wait(futures);
        for (final rows in results) {
          staging.addAll(rows);
          completed++;
          onProgress(completed / QuranConstants.totalSurahs, completed);
        }
      }

      if (staging.isEmpty) {
        return const Err<void>(
          NetworkFailure(
            code: 'tafsir_empty_download',
            message: 'تعذّر قراءة محتوى التفسير من الخادم.',
          ),
        );
      }

      // Commit atomically only after all 114 surahs succeeded.
      await _db.transaction(() async {
        await (_db.delete(
          _db.tafsirEntries,
        )..where((t) => t.editionSlug.equals(edition.slug))).go();
        await _db.batch((batch) {
          batch.insertAll(
            _db.tafsirEntries,
            staging,
            mode: InsertMode.insertOrReplace,
          );
        });
      });

      return const Success<void>(null);
    } on DioException catch (error) {
      return Err<void>(DioClient.mapDioError(error));
    } on Object catch (error) {
      return Err<void>(NetworkFailure.server(cause: error));
    }
  }

  Future<List<TafsirEntriesCompanion>> _fetchSurahEntries(
    TafsirEdition edition,
    int surahId,
    CancelToken? cancelToken,
  ) async {
    final url =
        '${AppConstants.tafsirCdnBaseUrl}${edition.remoteSlug}/$surahId.json';
    final response = await _dioClient.raw.get<dynamic>(
      url,
      cancelToken: cancelToken,
    );
    final body = response.data;
    final List<dynamic> list;
    if (body is List<dynamic>) {
      list = body;
    } else if (body is Map<String, dynamic> && body['ayahs'] is List<dynamic>) {
      list = body['ayahs'] as List<dynamic>;
    } else {
      throw const FormatException('Unexpected tafsir JSON payload');
    }

    final companions = <TafsirEntriesCompanion>[];
    for (final raw in list) {
      if (raw is! Map) {
        continue;
      }
      final map = Map<String, dynamic>.from(raw);
      final ayah = (map['ayah'] as num?)?.toInt();
      final text = (map['text'] as String?)?.trim() ?? '';
      if (ayah != null && ayah > 0 && text.isNotEmpty) {
        companions.add(
          TafsirEntriesCompanion.insert(
            editionSlug: edition.slug,
            surahId: surahId,
            ayahNumber: ayah,
            content: text,
          ),
        );
      }
    }
    return companions;
  }

  @override
  Future<Result<void>> deleteEdition(String editionSlug) async {
    if (editionSlug == TafsirEdition.muyassar.slug) {
      return const Err<void>(
        ValidationFailure(message: 'لا يمكن حذف التفسير الميسّر المدمج.'),
      );
    }
    try {
      await (_db.delete(
        _db.tafsirEntries,
      )..where((t) => t.editionSlug.equals(editionSlug))).go();
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        StorageFailure(message: 'تعذّر حذف بيانات التفسير.', cause: error),
      );
    }
  }
}
