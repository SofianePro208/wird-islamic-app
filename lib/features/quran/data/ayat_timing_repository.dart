import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';

/// Single ayah timestamp span inside a full-surah MP3 from MP3Quran Ayat Timing v3.
@immutable
final class AyahTimingEntry {
  const AyahTimingEntry({
    required this.ayahNumber,
    required this.startTime,
    required this.endTime,
  });

  final int ayahNumber;
  final Duration startTime;
  final Duration endTime;

  bool contains(Duration position) =>
      position >= startTime && position < endTime;
}

/// Complete sorted timing map for one `(readId, surahId)` pair.
@immutable
final class SurahAyatTiming {
  const SurahAyatTiming({
    required this.readId,
    required this.surahId,
    required this.entries,
  });

  final int readId;
  final int surahId;
  final List<AyahTimingEntry> entries;

  bool get isEmpty => entries.isEmpty;
  int get firstAyah => entries.isEmpty ? 1 : entries.first.ayahNumber;
  int get lastAyah => entries.isEmpty ? 1 : entries.last.ayahNumber;

  /// Looks up the exact timing span for [ayahNumber], or `null` if unavailable.
  AyahTimingEntry? entryFor(int ayahNumber) {
    var low = 0;
    var high = entries.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final item = entries[mid];
      if (item.ayahNumber == ayahNumber) {
        return item;
      }
      if (item.ayahNumber < ayahNumber) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return null;
  }

  /// Finds the active ayah corresponding to [position] inside the full-surah MP3.
  AyahTimingEntry? findAyahAt(Duration position) {
    if (entries.isEmpty) {
      return null;
    }
    if (position < entries.first.startTime) {
      return entries.first;
    }
    var low = 0;
    var high = entries.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final item = entries[mid];
      if (position < item.startTime) {
        high = mid - 1;
      } else if (position >= item.endTime && mid < entries.length - 1) {
        low = mid + 1;
      } else {
        return item;
      }
    }
    return entries[high.clamp(0, entries.length - 1)];
  }
}

/// Fetches, validates, and caches MP3Quran Ayat Timing v3 JSON maps locally.
final class AyatTimingRepository {
  AyatTimingRepository({
    required this._dioClient,
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String apiEndpoint =
      'https://www.mp3quran.net/api/v3/ayat_timing';

  final DioClient _dioClient;
  final Future<Directory> Function() _baseDirectoryProvider;
  final Map<String, SurahAyatTiming> _memoryCache = <String, SurahAyatTiming>{};

  String _key(int readId, int surahId) => '${readId}_$surahId';

  /// Parses raw MP3Quran `ayat_timing?surah=X&read=Y` JSON safely.
  ///
  /// Skips `ayah == 0` (Basmalah/Isti'adhah markers present on some reads) and
  /// repairs/filters malformed entries whose `end_time <= start_time`.
  static SurahAyatTiming? parseTimingJson(
    dynamic raw, {
    required int readId,
    required int surahId,
  }) {
    final list = raw is String ? jsonDecode(raw) : raw;
    if (list is! List<dynamic> || list.isEmpty) {
      return null;
    }
    final parsed = <AyahTimingEntry>[];
    final seen = <int>{};
    for (final item in list) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final ayah = (item['ayah'] as num?)?.toInt() ?? 0;
      final startMs = (item['start_time'] as num?)?.toInt();
      final endMs = (item['end_time'] as num?)?.toInt();
      if (ayah <= 0 || startMs == null || endMs == null || startMs < 0) {
        continue;
      }
      if (endMs <= startMs || !seen.add(ayah)) {
        continue;
      }
      parsed.add(
        AyahTimingEntry(
          ayahNumber: ayah,
          startTime: Duration(milliseconds: startMs),
          endTime: Duration(milliseconds: endMs),
        ),
      );
    }
    if (parsed.isEmpty) {
      return null;
    }
    parsed.sort((a, b) => a.ayahNumber.compareTo(b.ayahNumber));
    return SurahAyatTiming(
      readId: readId,
      surahId: surahId,
      entries: List<AyahTimingEntry>.unmodifiable(parsed),
    );
  }

  Future<File> _cacheFile(int readId, int surahId) async {
    final base = await _baseDirectoryProvider();
    final dir = Directory(p.join(base.path, 'wird_ayat_timing'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final s = surahId.toString().padLeft(3, '0');
    return File(p.join(dir.path, '${readId}_$s.json'));
  }

  /// Resolves timing from memory -> local disk cache -> live MP3Quran API v3.
  Future<Result<SurahAyatTiming>> getTiming({
    required int readId,
    required int surahId,
  }) async {
    final cacheKey = _key(readId, surahId);
    final mem = _memoryCache[cacheKey];
    if (mem != null) {
      return Success<SurahAyatTiming>(mem);
    }

    // 1. Check offline disk cache first.
    try {
      final file = await _cacheFile(readId, surahId);
      if (file.existsSync()) {
        final content = await file.readAsString();
        final parsed = parseTimingJson(
          content,
          readId: readId,
          surahId: surahId,
        );
        if (parsed != null) {
          _memoryCache[cacheKey] = parsed;
          return Success<SurahAyatTiming>(parsed);
        }
        await file.delete();
      }
    } on Object {
      // Fall through to remote fetch if cache is unreadable.
    }

    // 2. Fetch live timing map.
    final connected = await _dioClient.hasNetworkConnection();
    if (!connected) {
      return const Err<SurahAyatTiming>(NetworkFailure.noConnection());
    }

    try {
      final response = await _dioClient.raw.get<dynamic>(
        apiEndpoint,
        queryParameters: <String, Object>{'surah': surahId, 'read': readId},
      );
      final parsed = parseTimingJson(
        response.data,
        readId: readId,
        surahId: surahId,
      );
      if (parsed == null) {
        return const Err<SurahAyatTiming>(
          AudioFailure(
            code: 'ayat_timing_empty',
            message: 'لا تتوفر بيانات توقيت الآيات لهذه السورة حالياً.',
          ),
        );
      }

      // Persist compact JSON atomically so future seeks work offline.
      try {
        final file = await _cacheFile(readId, surahId);
        final part = File('${file.path}.part');
        final compact = jsonEncode(<Map<String, int>>[
          for (final e in parsed.entries)
            <String, int>{
              'ayah': e.ayahNumber,
              'start_time': e.startTime.inMilliseconds,
              'end_time': e.endTime.inMilliseconds,
            },
        ]);
        await part.writeAsString(compact, flush: true);
        await part.rename(file.path);
      } on Object {
        // Non-fatal: still return parsed in-memory timing.
      }

      _memoryCache[cacheKey] = parsed;
      return Success<SurahAyatTiming>(parsed);
    } on Object catch (error) {
      return Err<SurahAyatTiming>(
        AudioFailure(
          code: 'ayat_timing_fetch_failed',
          message: 'تعذّر جلب توقيت الآيات لهذا القارئ.',
          cause: error,
        ),
      );
    }
  }
}
