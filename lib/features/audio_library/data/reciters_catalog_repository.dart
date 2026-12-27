import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/storage/user_preferences.dart';
import '../../quran/domain/audio_entities.dart';

/// Loads the offline full MP3Quran v3 catalog (`assets/data/reciters_catalog.json`
/// — 303 moshafs / 247 reciters) lazily with in-memory caching and off-thread
/// JSON parsing via [compute], and optionally refreshes live from MP3Quran API v3
/// using atomic temp-file writes so favorites & downloads are never affected.
final class RecitersCatalogRepository {
  RecitersCatalogRepository({required this._dioClient, AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String assetPath = 'assets/data/reciters_catalog.json';
  static const String apiUrl =
      'https://www.mp3quran.net/api/v3/reciters?language=ar';
  static const String liveCacheFileName = 'reciters_catalog_live_v1.json';

  final DioClient _dioClient;
  final AssetBundle _bundle;
  List<QuranReciter>? _memoryCache;
  Future<List<QuranReciter>>? _inFlight;

  Future<File> _liveCacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, liveCacheFileName));
  }

  /// Loads live cached catalog if present and valid, otherwise the bundled asset.
  /// Cached in memory after first read so subsequent lookups are instantaneous.
  Future<List<QuranReciter>> loadOfflineCatalog() async {
    final cached = _memoryCache;
    if (cached != null) {
      return cached;
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<List<QuranReciter>> _loadAndParse() async {
    List<QuranReciter> bundled = const <QuranReciter>[];
    try {
      final raw = await _bundle.loadString(assetPath);
      bundled = await compute(parseCompactCatalogJson, raw);
    } on Object {
      bundled = QuranReciter.catalog;
    }

    try {
      final cacheFile = await _liveCacheFile();
      if (cacheFile.existsSync()) {
        final rawLive = await cacheFile.readAsString();
        final live = await compute(parseCompactCatalogJson, rawLive);
        if (live.length >= bundled.length && live.isNotEmpty) {
          QuranReciter.registerExtendedCatalog(live);
          _memoryCache = live;
          return live;
        }
      }
    } on Object {
      // Ignore corrupt cache and safely serve bundled catalog.
    }

    final resolved = bundled.isNotEmpty ? bundled : QuranReciter.catalog;
    QuranReciter.registerExtendedCatalog(resolved);
    _memoryCache = resolved;
    return resolved;
  }

  /// Fetches the latest reciters from MP3Quran API v3, merges curated metadata
  /// (stable legacy IDs, portraits, EveryAyah URLs, country labels), validates
  /// integrity, and saves atomically to app storage without altering favorites.
  Future<Result<List<QuranReciter>>> refreshFromApi() async {
    try {
      final response = await _dioClient.raw.get<Map<String, dynamic>>(apiUrl);
      final body = response.data;
      if (body == null) {
        return const Err<List<QuranReciter>>(
          NetworkFailure(
            code: 'mp3quran_empty',
            message: 'تعذّر قراءة استجابة خادم القراء. حاول مجدداً لاحقاً.',
          ),
        );
      }

      final rawReciters = body['reciters'];
      if (rawReciters is! List<dynamic> || rawReciters.isEmpty) {
        return const Err<List<QuranReciter>>(
          NetworkFailure(
            code: 'mp3quran_invalid',
            message: 'وصلت بيانات غير مكتملة من خادم القراء.',
          ),
        );
      }

      // Build lookup map from existing curated entries to preserve IDs & portraits.
      final curatedByServer = <String, QuranReciter>{};
      for (final r in QuranReciter.catalog) {
        curatedByServer[r.surahServerBaseUrl] = r;
      }

      final parsed = <QuranReciter>[];
      final seenIds = <String>{};
      for (final item in rawReciters) {
        if (item is! Map<String, dynamic>) {
          continue;
        }
        final recId = (item['id'] as num?)?.toInt() ?? 0;
        final rawName = (item['name'] as String?)?.trim() ?? '';
        final cleanName = rawName.replaceAll(RegExp(r'\s+'), ' ');
        final moshafs = item['moshaf'];
        if (cleanName.isEmpty || moshafs is! List<dynamic>) {
          continue;
        }
        for (final m in moshafs) {
          if (m is! Map<String, dynamic>) {
            continue;
          }
          final rawServer = (m['server'] as String?)?.trim() ?? '';
          if (!rawServer.startsWith('http')) {
            continue;
          }
          final server = rawServer.endsWith('/') ? rawServer : '$rawServer/';
          final moshafId = (m['id'] as num?)?.toInt() ?? 0;
          final rewayaId = (m['rewaya_id'] as num?)?.toInt() ?? 1;
          final rawMoshafName = (m['name'] as String?)?.trim() ?? '';
          final rawList = (m['surah_list'] as String?)?.trim() ?? '';
          final surahs = <int>{
            for (final token in rawList.split(','))
              if (int.tryParse(token.trim()) case final int s
                  when s >= 1 && s <= 114)
                s,
          };
          if (surahs.isEmpty) {
            continue;
          }

          final curated = curatedByServer[server];
          var id = curated?.id ?? 'mp3q_${recId}_$moshafId';
          if (seenIds.contains(id)) {
            id = '${id}_$moshafId';
          }
          seenIds.add(id);

          final style = rawMoshafName.contains('المعلم')
              ? RecitationStyle.muallim
              : (rawMoshafName.contains('المجود') ||
                        rawMoshafName.contains('مجود')
                    ? RecitationStyle.mujawwad
                    : RecitationStyle.murattal);
          final group = ReciterRiwayahGroup.fromRewayaId(rewayaId);
          final styleAr = rawMoshafName
              .replaceAll(RegExp(r'\s+'), ' ')
              .replaceAll(' - ', ' • ');

          parsed.add(
            QuranReciter(
              id: id,
              nameAr: curated?.nameAr ?? cleanName,
              riwayah: group == ReciterRiwayahGroup.warsh
                  ? AudioRiwayahPreference.warsh
                  : AudioRiwayahPreference.hafs,
              riwayahGroup: group,
              rewayaId: rewayaId,
              style: style,
              styleAr: styleAr.isEmpty ? group.labelAr : styleAr,
              countryAr: curated?.countryAr ?? '',
              surahServerBaseUrl: server,
              ayahServerBaseUrl: curated?.ayahServerBaseUrl,
              portraitUrl: curated?.portraitUrl,
              availableSurahIds: surahs.length >= 114
                  ? null
                  : Set<int>.unmodifiable(surahs),
            ),
          );
        }
      }

      if (parsed.length < 100) {
        return const Err<List<QuranReciter>>(
          NetworkFailure(
            code: 'mp3quran_too_few',
            message: 'القائمة المستلمة غير مكتملة. تم الاحتفاظ بالقائمة الحالية بأمان.',
          ),
        );
      }

      final curatedOrder = <String, int>{
        for (var i = 0; i < QuranReciter.catalog.length; i++)
          QuranReciter.catalog[i].id: i,
      };
      parsed.sort((a, b) {
        final aCur = curatedOrder[a.id] ?? 9999;
        final bCur = curatedOrder[b.id] ?? 9999;
        if (aCur != bCur) {
          return aCur.compareTo(bCur);
        }
        if (a.hasFullMushaf != b.hasFullMushaf) {
          return a.hasFullMushaf ? -1 : 1;
        }
        return a.nameAr.compareTo(b.nameAr);
      });

      final compactPayload = jsonEncode(<String, Object>{
        'v': 1,
        'src': 'mp3quran.net/api/v3',
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
        'items': parsed
            .map((r) => r.toCompactCatalogJson())
            .toList(growable: false),
      });

      // Atomic write: temp file -> rename.
      final target = await _liveCacheFile();
      final tmp = File('${target.path}.tmp');
      await tmp.writeAsString(compactPayload, flush: true);
      await tmp.rename(target.path);

      final frozen = List<QuranReciter>.unmodifiable(parsed);
      QuranReciter.registerExtendedCatalog(frozen);
      _memoryCache = frozen;
      return Success<List<QuranReciter>>(frozen);
    } on Object catch (error) {
      return Err<List<QuranReciter>>(
        NetworkFailure(
          code: 'mp3quran_refresh_failed',
          message: 'تعذّر تحديث قائمة القراء حالياً. تأكد من الاتصال بالإنترنت وحاول مجدداً.',
          cause: error,
        ),
      );
    }
  }

  /// Parses the compact `assets/data/reciters_catalog.json` format.
  static List<QuranReciter> parseCompactCatalogJson(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawItems = decoded['items'];
    if (rawItems is! List<dynamic>) {
      return const <QuranReciter>[];
    }
    final items = <QuranReciter>[];
    for (final entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        final parsed = QuranReciter.fromCompactCatalogJson(entry);
        if (parsed != null) {
          items.add(parsed);
        }
      }
    }
    return List<QuranReciter>.unmodifiable(items);
  }
}

final recitersCatalogRepositoryProvider = Provider<RecitersCatalogRepository>((
  ref,
) {
  return RecitersCatalogRepository(dioClient: ref.watch(dioClientProvider));
});

/// Async catalog notifier exposing all 303+ MP3Quran reciters offline-first
/// with live atomic refresh support.
class RecitersCatalogNotifier extends AsyncNotifier<List<QuranReciter>> {
  @override
  Future<List<QuranReciter>> build() {
    return ref.watch(recitersCatalogRepositoryProvider).loadOfflineCatalog();
  }

  Future<Result<int>> refreshFromApi() async {
    final res = await ref
        .read(recitersCatalogRepositoryProvider)
        .refreshFromApi();
    return res.when(
      success: (list) {
        if (ref.mounted) {
          state = AsyncData<List<QuranReciter>>(list);
        }
        return Success<int>(list.length);
      },
      failure: Err<int>.new,
    );
  }
}

final recitersCatalogProvider =
    AsyncNotifierProvider<RecitersCatalogNotifier, List<QuranReciter>>(
      RecitersCatalogNotifier.new,
    );
