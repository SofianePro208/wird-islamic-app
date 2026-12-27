import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/dio_client.dart';

/// Lightweight atomic disk cache for individual Verse-by-Verse ayah MP3 clips.
///
/// Replaying or repeating an ayah (`3× / 5× / ∞`) serves directly from local
/// storage with zero repeated network usage. Enforces a soft [maxCacheBytes]
/// cap so storage never grows unbounded.
final class AyahAudioCacheManager {
  AyahAudioCacheManager({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
    this.maxCacheBytes = 150 * 1024 * 1024,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;
  final int maxCacheBytes;
  final Set<String> _inFlight = <String>{};

  Future<Directory> _rootDir() async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, 'wird_ayah_cache'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _cacheFile(String reciterId, int surahId, int ayahNumber) async {
    final root = await _rootDir();
    final s = surahId.toString().padLeft(3, '0');
    final a = ayahNumber.toString().padLeft(3, '0');
    return File(p.join(root.path, reciterId, '$s$a.mp3'));
  }

  /// Returns a valid non-empty cached MP3 clip if present locally.
  Future<File?> getLocalAyahFile(
    String reciterId,
    int surahId,
    int ayahNumber,
  ) async {
    try {
      final file = await _cacheFile(reciterId, surahId, ayahNumber);
      if (file.existsSync()) {
        final len = await file.length();
        if (len > 512) {
          return file;
        }
        await file.delete();
      }
    } on Object {
      // Never block playback on cache read issues.
    }
    return null;
  }

  /// Downloads one ayah MP3 atomically (`.part` -> `.mp3`) in the background.
  /// Deduplicates concurrent requests for the same `(reciterId, surah, ayah)`.
  Future<File?> cacheAyah({
    required String reciterId,
    required int surahId,
    required int ayahNumber,
    required String url,
  }) async {
    final key = '$reciterId:$surahId:$ayahNumber';
    if (_inFlight.contains(key)) {
      return null;
    }
    final existing = await getLocalAyahFile(reciterId, surahId, ayahNumber);
    if (existing != null) {
      return existing;
    }
    _inFlight.add(key);
    File? partFile;
    try {
      final connected = await _dioClient.hasNetworkConnection();
      if (!connected) {
        return null;
      }
      final finalFile = await _cacheFile(reciterId, surahId, ayahNumber);
      partFile = File('${finalFile.path}.part');
      await finalFile.parent.create(recursive: true);
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      final response = await _dioClient.raw.download(url, partFile.path);
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300 || !partFile.existsSync()) {
        await _safeDelete(partFile);
        return null;
      }
      final len = await partFile.length();
      if (len <= 512) {
        await _safeDelete(partFile);
        return null;
      }
      final saved = await partFile.rename(finalFile.path);
      unawaited(_trimIfNeeded());
      return saved;
    } on Object {
      if (partFile != null) {
        await _safeDelete(partFile);
      }
      return null;
    } finally {
      _inFlight.remove(key);
    }
  }

  /// Total bytes currently held by cached ayah clips.
  Future<int> getCacheSizeBytes() async {
    var total = 0;
    try {
      final root = await _rootDir();
      await for (final entity in root.list(recursive: true)) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          total += await entity.length();
        }
      }
    } on Object {
      // Ignore transient filesystem errors.
    }
    return total;
  }

  /// Deletes all cached individual ayah MP3 files.
  Future<void> clearCache() async {
    try {
      final root = await _rootDir();
      if (root.existsSync()) {
        await root.delete(recursive: true);
      }
    } on Object {
      // Ignore cleanup errors.
    }
  }

  Future<void> _trimIfNeeded() async {
    try {
      final root = await _rootDir();
      final files = <({File file, int bytes, DateTime modified})>[];
      var total = 0;
      await for (final entity in root.list(recursive: true)) {
        if (entity is! File) {
          continue;
        }
        if (entity.path.endsWith('.part')) {
          await _safeDelete(entity);
          continue;
        }
        if (!entity.path.endsWith('.mp3')) {
          continue;
        }
        final stat = entity.statSync();
        total += stat.size;
        files.add((file: entity, bytes: stat.size, modified: stat.modified));
      }
      if (total <= maxCacheBytes) {
        return;
      }
      files.sort((a, b) => a.modified.compareTo(b.modified));
      for (final item in files) {
        if (total <= (maxCacheBytes * 0.8).round()) {
          break;
        }
        await _safeDelete(item.file);
        total -= item.bytes;
      }
    } on Object {
      // Best-effort LRU eviction.
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Ignore missing/locked temp files.
    }
  }
}
