import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';
import '../domain/ruqyah_entities.dart';

List<RuqyahItem> _parseRuqyahJson(String raw) {
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  return List<RuqyahItem>.unmodifiable(
    (decoded['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RuqyahItem.fromJson),
  );
}

/// Loads offline Ruqyah Shariah text/supplications from bundled JSON and
/// manages atomic offline MP3 downloads (`*.part` -> `*.mp3`) for audio Ruqyah.
final class RuqyahRepository {
  RuqyahRepository({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
    AssetBundle? bundle,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory,
       _bundle = bundle ?? rootBundle;

  static const String assetPath = 'assets/data/ruqyah_shariah.json';

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;
  final AssetBundle _bundle;
  List<RuqyahItem>? _itemsCache;
  Future<List<RuqyahItem>>? _itemsInFlight;

  Future<List<RuqyahItem>> loadItems() async {
    final existing = _itemsCache;
    if (existing != null) {
      return existing;
    }
    return _itemsInFlight ??= _bundle
        .loadString(assetPath)
        .then((raw) => compute(_parseRuqyahJson, raw))
        .then((parsed) {
          _itemsCache = parsed;
          return parsed;
        })
        .whenComplete(() => _itemsInFlight = null);
  }

  Future<Directory> _rootDir() async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, 'wird_ruqyah'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _finalFile(String trackId) async {
    final root = await _rootDir();
    final safeId = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File(p.join(root.path, '$safeId.mp3'));
  }

  Future<File?> getLocalTrackFile(String trackId) async {
    final file = await _finalFile(trackId);
    if (file.existsSync()) {
      final length = await file.length();
      if (length > 0) {
        return file;
      }
      await file.delete();
    }
    return null;
  }

  Future<Set<String>> listDownloadedTrackIds() async {
    final root = await _rootDir();
    final ids = <String>{};
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final name = p.basename(entity.path);
      if (name.endsWith('.part')) {
        await _safeDelete(entity);
        continue;
      }
      if (!name.endsWith('.mp3')) {
        continue;
      }
      final len = await entity.length();
      if (len == 0) {
        await _safeDelete(entity);
        continue;
      }
      ids.add(p.basenameWithoutExtension(name));
    }
    return Set<String>.unmodifiable(ids);
  }

  Future<Result<File>> downloadTrack({
    required RuqyahAudioTrack track,
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final existing = await getLocalTrackFile(track.id);
    if (existing != null) {
      onProgress(1.0);
      return Success<File>(existing);
    }

    final connected = await _dioClient.hasNetworkConnection();
    if (!connected) {
      return const Err<File>(NetworkFailure.noConnection());
    }

    final finalFile = await _finalFile(track.id);
    final partFile = File('${finalFile.path}.part');

    try {
      await finalFile.parent.create(recursive: true);
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      final response = await _dioClient.raw.download(
        track.url,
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
        AudioFailure(message: 'تعذّر حفظ ملف الرقية محلياً.', cause: error),
      );
    }
  }

  Future<void> deleteTrack(String trackId) async {
    final file = await _finalFile(trackId);
    await _safeDelete(file);
    await _safeDelete(File('${file.path}.part'));
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Best-effort cleanup of temp/deleted audio files.
    }
  }
}
