import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';
import '../domain/mushaf_edition_entities.dart';

/// Disk cache and atomic downloader for scanned Mushaf page images and
/// optional ayah bounding-box coordinate CSV files.
///
/// Guarantees:
/// - Writes to `.part` temporary files and validates PNG/JPEG magic bytes
///   before atomically renaming to the final cache file.
/// - Deduplicates concurrent fetches for the same `editionId:page`.
/// - Prefetches neighbors (`page+1`, `page+2`, `page-1`) non-blockingly.
final class MushafPageCacheManager {
  MushafPageCacheManager({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;
  final Map<String, Future<Result<File>>> _inFlight =
      <String, Future<Result<File>>>{};
  final Map<String, Map<int, List<AyahPageCoord>>> _coordsMemoryCache =
      <String, Map<int, List<AyahPageCoord>>>{};

  static bool hasValidImageMagicBytes(List<int> bytes, String extension) {
    if (bytes.length < 4) {
      return false;
    }
    final ext = extension.toLowerCase();
    if (ext == 'png') {
      return bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47;
    }
    if (ext == 'jpg' || ext == 'jpeg') {
      return bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    }
    return bytes.isNotEmpty;
  }

  Future<Directory> _editionDir(String editionId) async {
    final base = await _baseDirectoryProvider();
    final safe = editionId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final dir = Directory(p.join(base.path, 'wird_mushaf', safe));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _finalPageFile(MushafEdition edition, int page) async {
    final dir = await _editionDir(edition.id);
    return File(p.join(dir.path, edition.fileNameForPage(page)));
  }

  Future<File> _coordsFile(MushafEdition edition) async {
    final dir = await _editionDir(edition.id);
    return File(p.join(dir.path, 'ayah_coords.csv'));
  }

  /// Returns a completed cached page file if it exists and is non-empty.
  Future<File?> getLocalPageFile(MushafEdition edition, int page) async {
    final file = await _finalPageFile(edition, page);
    if (!file.existsSync()) {
      return null;
    }
    final len = await file.length();
    if (len > 0) {
      return file;
    }
    await _safeDelete(file);
    return null;
  }

  /// Fetches [page] from local cache if available, otherwise downloads it
  /// atomically via `.part` with image magic-byte validation.
  Future<Result<File>> fetchPage(
    MushafEdition edition,
    int page, {
    CancelToken? cancelToken,
  }) async {
    final safePage = edition.clampPage(page);
    final existing = await getLocalPageFile(edition, safePage);
    if (existing != null) {
      return Success<File>(existing);
    }

    final key = '${edition.id}:$safePage';
    final inflight = _inFlight[key];
    if (inflight != null) {
      return inflight;
    }

    final future = _downloadPageInternal(
      edition,
      safePage,
      cancelToken: cancelToken,
    );
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight[key], future)) {
        unawaited(_inFlight.remove(key));
      }
    }
  }

  Future<Result<File>> _downloadPageInternal(
    MushafEdition edition,
    int page, {
    CancelToken? cancelToken,
  }) async {
    final connected = await _dioClient.hasNetworkConnection();
    if (!connected) {
      return const Err<File>(NetworkFailure.noConnection());
    }

    final finalFile = await _finalPageFile(edition, page);
    final partFile = File('${finalFile.path}.part');
    try {
      await finalFile.parent.create(recursive: true);
      await _safeDelete(partFile);

      final response = await _dioClient.raw.download(
        edition.pageUrl(page),
        partFile.path,
        cancelToken: cancelToken,
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        await _safeDelete(partFile);
        return Err<File>(NetworkFailure.server(statusCode: status));
      }

      if (!partFile.existsSync()) {
        return const Err<File>(
          NetworkFailure(
            code: 'mushaf_save_failed',
            message: 'تعذّر حفظ صورة الصفحة محلياً.',
          ),
        );
      }

      final length = await partFile.length();
      if (length < 16) {
        await _safeDelete(partFile);
        return const Err<File>(
          NetworkFailure(
            code: 'mushaf_incomplete_image',
            message: 'الصورة المحمّلة غير مكتملة. حاول مجدداً.',
          ),
        );
      }

      final head = await partFile.openRead(0, 8).first;
      if (!hasValidImageMagicBytes(head, edition.extension)) {
        await _safeDelete(partFile);
        return const Err<File>(
          NetworkFailure(
            code: 'mushaf_invalid_image',
            message: 'الملف المُستلم ليس صورة صالحة. تم حذفه بأمان.',
          ),
        );
      }

      final renamed = await partFile.rename(finalFile.path);
      return Success<File>(renamed);
    } on DioException catch (error) {
      await _safeDelete(partFile);
      return Err<File>(DioClient.mapDioError(error));
    } on Object catch (error) {
      await _safeDelete(partFile);
      return Err<File>(
        NetworkFailure(
          code: 'mushaf_download_error',
          message: 'تعذّر تحميل صفحة المصحف حالياً.',
          cause: error,
        ),
      );
    }
  }

  /// Non-blocking prefetch of `page+1`, `page+2`, and `page-1` for zero-lag turns.
  void prefetchAround(MushafEdition edition, int currentPage) {
    final targets = <int>[currentPage + 1, currentPage + 2, currentPage - 1];
    for (final pNum in targets) {
      if (pNum >= 1 && pNum <= edition.totalPages) {
        unawaited(fetchPage(edition, pNum));
      }
    }
  }

  /// Downloads/caches optional ayah coordinate CSV for editions supporting tap highlights.
  Future<Result<Map<int, List<AyahPageCoord>>>> loadAyahCoords(
    MushafEdition edition,
  ) async {
    if (!edition.hasAyahCoordinates) {
      return const Success<Map<int, List<AyahPageCoord>>>(
        <int, List<AyahPageCoord>>{},
      );
    }
    final memo = _coordsMemoryCache[edition.id];
    if (memo != null) {
      return Success<Map<int, List<AyahPageCoord>>>(memo);
    }

    final file = await _coordsFile(edition);
    try {
      if (!file.existsSync() || await file.length() == 0) {
        final connected = await _dioClient.hasNetworkConnection();
        if (!connected) {
          return const Err<Map<int, List<AyahPageCoord>>>(
            NetworkFailure.noConnection(),
          );
        }
        final partFile = File('${file.path}.part');
        await _safeDelete(partFile);
        final res = await _dioClient.raw.download(
          edition.coordsCsvUrl!,
          partFile.path,
        );
        final status = res.statusCode ?? 0;
        if (status < 200 || status >= 300) {
          await _safeDelete(partFile);
          return Err<Map<int, List<AyahPageCoord>>>(
            NetworkFailure.server(statusCode: status),
          );
        }
        await partFile.rename(file.path);
      }

      final csv = await file.readAsString();
      final parsed = AyahPageCoord.parseCsv(
        csv,
        referenceWidth: edition.referenceWidth,
        referenceHeight: edition.referenceHeight,
      );
      _coordsMemoryCache[edition.id] = parsed;
      return Success<Map<int, List<AyahPageCoord>>>(parsed);
    } on DioException catch (error) {
      return Err<Map<int, List<AyahPageCoord>>>(DioClient.mapDioError(error));
    } on Object catch (error) {
      return Err<Map<int, List<AyahPageCoord>>>(
        NetworkFailure(
          code: 'mushaf_coords_error',
          message: 'تعذّر تحميل إحداثيات الآيات لهذه الطبعة.',
          cause: error,
        ),
      );
    }
  }

  /// Counts downloaded pages & bytes used on disk and purges leftover `.part` files.
  Future<MushafEditionStats> getEditionStats(MushafEdition edition) async {
    final dir = await _editionDir(edition.id);
    var count = 0;
    var bytes = 0;
    final expectedExt = '.${edition.extension.toLowerCase()}';
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final name = p.basename(entity.path);
      if (name.endsWith('.part')) {
        await _safeDelete(entity);
        continue;
      }
      final len = await entity.length();
      if (len == 0) {
        await _safeDelete(entity);
        continue;
      }
      bytes += len;
      if (name.toLowerCase().endsWith(expectedExt)) {
        count++;
      }
    }
    return MushafEditionStats(
      editionId: edition.id,
      downloadedPages: count.clamp(0, edition.totalPages),
      totalPages: edition.totalPages,
      bytesUsed: bytes,
    );
  }

  /// Lists page numbers not yet downloaded for resumable full-edition queues.
  Future<List<int>> missingPages(MushafEdition edition) async {
    final dir = await _editionDir(edition.id);
    final existing = <String>{};
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        final name = p.basename(entity.path);
        if (!name.endsWith('.part') && await entity.length() > 0) {
          existing.add(name);
        }
      }
    }
    final missing = <int>[];
    for (var page = 1; page <= edition.totalPages; page++) {
      if (!existing.contains(edition.fileNameForPage(page))) {
        missing.add(page);
      }
    }
    return missing;
  }

  /// Deletes every cached page and coordinate file for [edition].
  Future<void> deleteEdition(MushafEdition edition) async {
    _coordsMemoryCache.remove(edition.id);
    final dir = await _editionDir(edition.id);
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Best-effort cleanup of temp/empty cache files.
    }
  }
}
