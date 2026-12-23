import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/dio_client.dart';
import '../../quran/domain/audio_entities.dart';

/// Smart local disk cache for verified reciter portraits.
///
/// Downloads on demand with an atomic `.part` write, descriptive `User-Agent`,
/// and a failure cooldown so offline devices or rate-limited CDNs never stall
/// the UI or emit repeated failing requests.
final class ReciterPortraitCache {
  ReciterPortraitCache({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationSupportDirectory;

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;
  final Map<String, Future<File?>> _inFlight = <String, Future<File?>>{};
  final Map<String, DateTime> _failureCooldownUntil = <String, DateTime>{};

  static const Duration _cooldown = Duration(hours: 1);

  Future<Directory> _dir() async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, 'reciter_portraits'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _cacheKey(QuranReciter reciter) {
    final url = reciter.portraitUrl;
    if (url == null || url.isEmpty) {
      return reciter.id;
    }
    // Share cache between Hafs/Warsh/Mujawwad editions of the same reciter.
    return url.hashCode.toUnsigned(32).toRadixString(16);
  }

  /// Synchronously checks an already-known local path or returns cached file.
  Future<File?> getCachedFile(QuranReciter reciter) async {
    final url = reciter.portraitUrl;
    if (url == null || url.isEmpty) {
      return null;
    }
    try {
      final dir = await _dir();
      final file = File(p.join(dir.path, '${_cacheKey(reciter)}.img'));
      if (file.existsSync() && await file.length() > 128) {
        return file;
      }
      return null;
    } on Object {
      return null;
    }
  }

  /// Returns the cached portrait file or fetches and persists it atomically.
  Future<File?> resolvePortrait(QuranReciter reciter) async {
    final url = reciter.portraitUrl;
    if (url == null || url.isEmpty) {
      return null;
    }
    final key = _cacheKey(reciter);
    final cached = await getCachedFile(reciter);
    if (cached != null) {
      return cached;
    }

    final cooldown = _failureCooldownUntil[key];
    if (cooldown != null && DateTime.now().isBefore(cooldown)) {
      return null;
    }

    final existingTask = _inFlight[key];
    if (existingTask != null) {
      return existingTask;
    }

    final task = _download(reciter, key, url);
    _inFlight[key] = task;
    try {
      return await task;
    } finally {
      unawaited(_inFlight.remove(key));
    }
  }

  Future<File?> _download(QuranReciter reciter, String key, String url) async {
    try {
      final connected = await _dioClient.hasNetworkConnection();
      if (!connected) {
        _failureCooldownUntil[key] = DateTime.now().add(
          const Duration(minutes: 5),
        );
        return null;
      }
      final dir = await _dir();
      final finalFile = File(p.join(dir.path, '$key.img'));
      final partFile = File('${finalFile.path}.part');
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      final response = await _dioClient.raw.download(
        url,
        partFile.path,
        options: Options(
          headers: const <String, String>{
            'User-Agent': 'WirdQuranApp/1.0 (offline Islamic app)',
          },
          receiveTimeout: const Duration(seconds: 12),
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300 || !partFile.existsSync()) {
        await _safeDelete(partFile);
        _failureCooldownUntil[key] = DateTime.now().add(_cooldown);
        return null;
      }
      final length = await partFile.length();
      if (length <= 128) {
        await _safeDelete(partFile);
        _failureCooldownUntil[key] = DateTime.now().add(_cooldown);
        return null;
      }
      return await partFile.rename(finalFile.path);
    } on Object {
      _failureCooldownUntil[key] = DateTime.now().add(_cooldown);
      return null;
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Ignore cleanup failures.
    }
  }
}
