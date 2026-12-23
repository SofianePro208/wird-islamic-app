import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';
import '../domain/audio_entities.dart';

/// Manages offline surah MP3 downloads with atomic temp-file writes (`.part`
/// renamed to `.mp3` only after complete download) to prevent corrupt audio.
final class AudioDownloadManager {
  AudioDownloadManager({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;

  Future<Directory> _rootDir() async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, 'wird_audio'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _finalFile(String reciterId, int surahId) async {
    final root = await _rootDir();
    final code = surahId.toString().padLeft(3, '0');
    return File(p.join(root.path, reciterId, '$code.mp3'));
  }

  /// Returns the completed local MP3 file if it exists and is non-empty.
  Future<File?> getLocalSurahFile(String reciterId, int surahId) async {
    final file = await _finalFile(reciterId, surahId);
    if (file.existsSync()) {
      final length = await file.length();
      if (length > 0) {
        return file;
      }
      await file.delete();
    }
    return null;
  }

  /// Downloads a full surah atomically via `.part` temporary file and renames
  /// only after HTTP 200 and non-zero byte verification.
  Future<Result<File>> downloadSurah({
    required QuranReciter reciter,
    required int surahId,
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final existing = await getLocalSurahFile(reciter.id, surahId);
    if (existing != null) {
      onProgress(1.0);
      return Success<File>(existing);
    }

    final connected = await _dioClient.hasNetworkConnection();
    if (!connected) {
      return const Err<File>(NetworkFailure.noConnection());
    }

    final finalFile = await _finalFile(reciter.id, surahId);
    final partFile = File('${finalFile.path}.part');

    try {
      await finalFile.parent.create(recursive: true);
      if (partFile.existsSync()) {
        await partFile.delete();
      }

      final response = await _dioClient.raw.download(
        reciter.surahUrl(surahId),
        partFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        },
      );

      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        await _safeDelete(partFile);
        return Err<File>(NetworkFailure.server(statusCode: status));
      }

      if (!partFile.existsSync() || await partFile.length() == 0) {
        await _safeDelete(partFile);
        return const Err<File>(
          AudioFailure(
            message: 'الملف المحمّل غير مكتمل. تم حذفه لحماية جهازك.',
          ),
        );
      }

      final renamed = await partFile.rename(finalFile.path);
      onProgress(1.0);
      return Success<File>(renamed);
    } on DioException catch (error) {
      await _safeDelete(partFile);
      return Err<File>(DioClient.mapDioError(error));
    } on Object catch (error) {
      await _safeDelete(partFile);
      return Err<File>(
        AudioFailure(message: 'تعذّر حفظ التلاوة على الجهاز.', cause: error),
      );
    }
  }

  /// Lists all completed downloaded surahs and removes leftover `.part` files.
  Future<Result<List<DownloadedSurahAudio>>> listDownloads() async {
    try {
      final root = await _rootDir();
      final items = <DownloadedSurahAudio>[];
      await for (final reciterEntity in root.list(followLinks: false)) {
        if (reciterEntity is! Directory) {
          continue;
        }
        final reciterId = p.basename(reciterEntity.path);
        await for (final fileEntity in reciterEntity.list(followLinks: false)) {
          if (fileEntity is! File) {
            continue;
          }
          final name = p.basename(fileEntity.path);
          if (name.endsWith('.part')) {
            await _safeDelete(fileEntity);
            continue;
          }
          if (!name.endsWith('.mp3')) {
            continue;
          }
          final surahNum = int.tryParse(p.basenameWithoutExtension(name));
          if (surahNum == null) {
            continue;
          }
          final bytes = await fileEntity.length();
          if (bytes == 0) {
            await _safeDelete(fileEntity);
            continue;
          }
          items.add(
            DownloadedSurahAudio(
              reciterId: reciterId,
              surahId: surahNum,
              filePath: fileEntity.path,
              bytes: bytes,
            ),
          );
        }
      }
      items.sort((a, b) {
        final cmp = a.reciterId.compareTo(b.reciterId);
        return cmp != 0 ? cmp : a.surahId.compareTo(b.surahId);
      });
      return Success<List<DownloadedSurahAudio>>(items);
    } on Object catch (error) {
      return Err<List<DownloadedSurahAudio>>(StorageFailure(cause: error));
    }
  }

  Future<Result<void>> deleteSurah(String reciterId, int surahId) async {
    try {
      final file = await _finalFile(reciterId, surahId);
      await _safeDelete(file);
      await _safeDelete(File('${file.path}.part'));
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(StorageFailure(cause: error));
    }
  }

  Future<Result<void>> deleteReciter(String reciterId) async {
    try {
      final root = await _rootDir();
      final dir = Directory(p.join(root.path, reciterId));
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(StorageFailure(cause: error));
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Ignore cleanup failure for missing/locked temp files.
    }
  }
}
