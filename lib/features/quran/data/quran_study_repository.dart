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
import '../domain/quran_study_entities.dart';

Map<String, String> _parseKeyValueEntriesJson(String raw) {
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final entries = decoded['entries'] as Map<String, dynamic>? ?? const {};
  return Map<String, String>.unmodifiable({
    for (final e in entries.entries)
      if (e.value is String && (e.value as String).trim().isNotEmpty)
        e.key: (e.value as String).trim(),
  });
}

/// Offline repository for bundled Gharib al-Quran and Asbab al-Nuzul datasets
/// (never loaded until requested, parsed via [compute], cached once in memory).
final class QuranStudyRepository {
  QuranStudyRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Map<String, String>? _gharibMap;
  Map<String, String>? _asbabMap;
  Future<Map<String, String>>? _gharibInFlight;
  Future<Map<String, String>>? _asbabInFlight;

  static const String gharibAssetPath = 'assets/data/gharib_quran.json';
  static const String asbabAssetPath = 'assets/data/asbab_nuzul.json';

  Future<Map<String, String>> _loadGharib() async {
    final existing = _gharibMap;
    if (existing != null) return existing;
    return _gharibInFlight ??= _bundle
        .loadString(gharibAssetPath)
        .then((raw) => compute(_parseKeyValueEntriesJson, raw))
        .then((parsed) {
          _gharibMap = parsed;
          return parsed;
        })
        .whenComplete(() => _gharibInFlight = null);
  }

  Future<Map<String, String>> _loadAsbab() async {
    final existing = _asbabMap;
    if (existing != null) return existing;
    return _asbabInFlight ??= _bundle
        .loadString(asbabAssetPath)
        .then((raw) => compute(_parseKeyValueEntriesJson, raw))
        .then((parsed) {
          _asbabMap = parsed;
          return parsed;
        })
        .whenComplete(() => _asbabInFlight = null);
  }

  Future<GharibEntry?> getGharib(int surahId, int ayahNumber) async {
    final map = await _loadGharib();
    final raw = map['$surahId:$ayahNumber'];
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return GharibEntry(
      surahId: surahId,
      ayahNumber: ayahNumber,
      rawText: raw,
      terms: GharibEntry.parseTerms(raw),
    );
  }

  Future<AsbabNuzulEntry?> getAsbabNuzul(int surahId, int ayahNumber) async {
    final map = await _loadAsbab();
    final raw = map['$surahId:$ayahNumber'];
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return AsbabNuzulEntry(
      surahId: surahId,
      ayahNumber: ayahNumber,
      text: raw,
      sourceAr: 'أسباب النزول للإمام الواحدي',
    );
  }
}

/// Atomic on-demand disk cache for English (Saheeh International) and French
/// (Muhammad Hamidullah) Quran translations.
final class TranslationCacheManager {
  TranslationCacheManager({
    required this._dioClient,
    this._baseDirectoryProvider,
  });

  final DioClient _dioClient;
  final Future<Directory> Function()? _baseDirectoryProvider;
  final Map<String, Map<String, String>> _memoryCache = {};

  Future<Directory> _dir() async {
    final root = _baseDirectoryProvider != null
        ? await _baseDirectoryProvider()
        : await getApplicationSupportDirectory();
    final dir = Directory(p.join(root.path, 'wird_translations'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _finalFile(String editionId) async {
    final dir = await _dir();
    return File(p.join(dir.path, '$editionId.json'));
  }

  Future<List<TranslationEditionStatus>> listStatuses() async {
    final statuses = <TranslationEditionStatus>[];
    for (final edition in TranslationEdition.catalog) {
      final file = await _finalFile(edition.id);
      final exists = file.existsSync();
      statuses.add(
        TranslationEditionStatus(
          edition: edition,
          isDownloaded: exists,
          sizeBytes: exists ? await file.length() : 0,
        ),
      );
    }
    return statuses;
  }

  Future<bool> isDownloaded(String editionId) async {
    final file = await _finalFile(editionId);
    return file.existsSync() && (await file.length()) > 1000;
  }

  /// Parses AlQuran.cloud JSON into a compact `{ "s:a": "text" }` map and
  /// validates that all 114 surahs / 6,236 ayahs are present.
  static Map<String, String> parseAlQuranCloudPayload(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('Invalid translation payload');
    }
    final data = decoded['data'];
    if (data is! Map) {
      throw const FormatException('Missing translation data object');
    }
    final surahs = data['surahs'];
    if (surahs is! List || surahs.length != 114) {
      throw const FormatException('Incomplete surah count in translation');
    }
    final result = <String, String>{};
    for (final surah in surahs) {
      if (surah is! Map) continue;
      final sId = (surah['number'] as num?)?.toInt();
      final ayahs = surah['ayahs'];
      if (sId == null || ayahs is! List) continue;
      for (final ayah in ayahs) {
        if (ayah is! Map) continue;
        final aNo = (ayah['numberInSurah'] as num?)?.toInt();
        final text = (ayah['text'] as String?)?.trim() ?? '';
        if (aNo != null && text.isNotEmpty) {
          result['$sId:$aNo'] = text;
        }
      }
    }
    if (result.length != 6236) {
      throw FormatException(
        'Unexpected ayah count in translation: ${result.length}',
      );
    }
    return result;
  }

  Future<Result<void>> downloadEdition({
    required TranslationEdition edition,
    CancelToken? cancelToken,
    void Function(double progress)? onProgress,
  }) async {
    final dir = await _dir();
    final partFile = File(p.join(dir.path, '${edition.id}.part'));
    final finalFile = File(p.join(dir.path, '${edition.id}.json'));
    try {
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      final response = await _dioClient.raw.get<String>(
        edition.downloadUrl,
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.plain),
        onReceiveProgress: (int received, int total) {
          if (onProgress == null) return;
          if (total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          } else {
            onProgress(0.3);
          }
        },
      );
      final raw = response.data;
      if (raw == null || raw.isEmpty) {
        throw const FormatException('Empty response body');
      }
      final map = parseAlQuranCloudPayload(raw);
      await partFile.writeAsString(jsonEncode(map), flush: true);
      if (finalFile.existsSync()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      _memoryCache[edition.id] = map;
      onProgress?.call(1.0);
      return const Success<void>(null);
    } on DioException catch (error) {
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      if (CancelToken.isCancel(error)) {
        return const Err<void>(
          NetworkFailure(
            code: 'translation_cancelled',
            message: 'تم إلغاء تحميل الترجمة.',
          ),
        );
      }
      return Err<void>(
        NetworkFailure(
          code: 'translation_download_failed',
          message: 'تعذّر تحميل الترجمة. تحقّق من اتصالك بالإنترنت.',
          cause: error,
        ),
      );
    } on Object catch (error) {
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      return Err<void>(
        StorageFailure(
          code: 'translation_invalid_payload',
          message: 'تعذّر التحقق من سلامة ملف الترجمة.',
          cause: error,
        ),
      );
    }
  }

  Future<Map<String, String>?> _loadCached(String editionId) async {
    if (_memoryCache.containsKey(editionId)) {
      return _memoryCache[editionId];
    }
    final file = await _finalFile(editionId);
    if (!file.existsSync()) {
      return null;
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final map = {
        for (final entry in decoded.entries)
          if (entry.value is String) entry.key: entry.value as String,
      };
      _memoryCache[editionId] = map;
      return map;
    } on Object {
      return null;
    }
  }

  Future<String?> getVerseTranslation({
    required String editionId,
    required int surahId,
    required int ayahNumber,
  }) async {
    final map = await _loadCached(editionId);
    if (map == null) {
      return null;
    }
    return map['$surahId:$ayahNumber'];
  }

  Future<void> deleteEdition(String editionId) async {
    _memoryCache.remove(editionId);
    final file = await _finalFile(editionId);
    if (file.existsSync()) {
      await file.delete();
    }
    final dir = await _dir();
    final part = File(p.join(dir.path, '$editionId.part'));
    if (part.existsSync()) {
      await part.delete();
    }
  }
}
