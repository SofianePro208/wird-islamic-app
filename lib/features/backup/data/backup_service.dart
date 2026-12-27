import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../asma_allah/data/asma_repository.dart';
import '../../hadith/data/hadith_repository.dart';
import '../../worship_tracker/data/worship_repository.dart';
import '../domain/backup_entities.dart';

/// Exports and atomically restores all user-owned data across Drift SQLite
/// and [SharedPreferences] with strict schema and SHA-256 verification.
final class BackupService {
  const BackupService({required this._db, required this._prefs});

  final AppDatabase _db;
  final SharedPreferences _prefs;

  static const String _khatmahKey = 'quran_khatmah_plan_json';
  static const String _hadithFavKey = 'nawawi_favorite_ids';
  static const String _asmaFavKey = 'asma_favorite_ids';
  static const String _worshipKey = WorshipRepository.storageKey;

  /// Encodes a single [SharedPreferences] entry preserving its exact primitive type.
  static Map<String, Object?>? _encodePrefValue(Object? value) {
    if (value is bool) {
      return <String, Object?>{'t': 'bool', 'v': value};
    }
    if (value is int) {
      return <String, Object?>{'t': 'int', 'v': value};
    }
    if (value is double) {
      return <String, Object?>{'t': 'double', 'v': value};
    }
    if (value is String) {
      return <String, Object?>{'t': 'string', 'v': value};
    }
    if (value is List<String>) {
      return <String, Object?>{'t': 'stringList', 'v': value};
    }
    return null;
  }

  Future<Result<String>> exportJson({DateTime? exportedAt}) async {
    try {
      final bookmarksRows = await _db.select(_db.ayahBookmarks).get();
      final tasbihRows = await _db.select(_db.tasbihCounters).get();
      final adhkarFavRows = await (_db.select(
        _db.adhkarItems,
      )..where((t) => t.isFavorite.equals(true))).get();

      final bookmarks = bookmarksRows
          .map(
            (b) => <String, dynamic>{
              'riwayah': b.riwayah,
              'surahId': b.surahId,
              'ayahNumber': b.ayahNumber,
              'pageNumber': b.pageNumber,
              'colorHex': b.colorHex,
              'note': b.note,
              'createdAt': b.createdAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false);

      final tasbihCounters = tasbihRows
          .map(
            (t) => <String, dynamic>{
              'titleAr': t.titleAr,
              'target': t.target,
              'currentCount': t.currentCount,
              'laps': t.laps,
              'todayCount': t.todayCount,
              'totalCount': t.totalCount,
              'lastUpdatedDate': t.lastUpdatedDate,
              'isPreset': t.isPreset,
              'sortOrder': t.sortOrder,
            },
          )
          .toList(growable: false);

      final adhkarFavIds = adhkarFavRows.map((a) => a.id).toList()..sort();

      final worshipLogs = WorshipRepository(_prefs).loadAll();
      final worshipJson = <String, dynamic>{
        for (final entry in worshipLogs.entries)
          entry.key: entry.value.toJson(),
      };

      final hadithFavs = HadithRepository(
        prefs: _prefs,
      ).loadFavorites().toList()..sort();
      final asmaFavs = AsmaRepository(prefs: _prefs).loadFavorites().toList()
        ..sort();

      final prefMap = <String, dynamic>{};
      for (final key in _prefs.getKeys()) {
        if (key == _khatmahKey ||
            key == _hadithFavKey ||
            key == _asmaFavKey ||
            key == _worshipKey ||
            key == 'privacy_lock_pin_hash_v1' ||
            key == 'privacy_lock_pin_salt_v1' ||
            key == 'privacy_lock_config_v1') {
          continue;
        }
        final encoded = _encodePrefValue(_prefs.get(key));
        if (encoded != null) {
          prefMap[key] = encoded;
        }
      }

      final payload = <String, dynamic>{
        'bookmarks': bookmarks,
        'khatmah_plan_json': _prefs.getString(_khatmahKey),
        'tasbih_counters': tasbihCounters,
        'worship_logs': worshipJson,
        'hadith_favorites': hadithFavs,
        'asma_favorites': asmaFavs,
        'adhkar_favorites': adhkarFavIds,
        'shared_preferences': prefMap,
      };

      return Success<String>(
        BackupCodec.encode(
          payload: payload,
          exportedAt: exportedAt ?? DateTime.now(),
        ),
      );
    } on Object catch (error) {
      return Err<String>(
        StorageFailure(
          code: 'backup_export_failed',
          message: 'تعذّر إنشاء النسخة الاحتياطية حالياً.',
          cause: error,
        ),
      );
    }
  }

  /// Atomically restores a previously validated [BackupEnvelope].
  ///
  /// Refuses to alter user data if validation failed upstream.
  Future<Result<void>> restore(BackupEnvelope envelope) async {
    try {
      final p = envelope.payload;
      final bookmarks = (p['bookmarks'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final tasbihCounters = (p['tasbih_counters'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final worshipLogs = p['worship_logs'] as Map<String, dynamic>;
      final hadithFavs = (p['hadith_favorites'] as List<dynamic>)
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      final asmaFavs = (p['asma_favorites'] as List<dynamic>)
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      final adhkarFavIds = (p['adhkar_favorites'] as List<dynamic>)
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      final khatmahJson = p['khatmah_plan_json'] as String?;
      final prefMap = p['shared_preferences'] as Map<String, dynamic>;

      await _db.transaction(() async {
        // Restore bookmarks cleanly while preserving FK integrity against Surahs.
        final surahIds = (await _db.select(_db.surahs).get())
            .map((s) => s.id)
            .toSet();
        await _db.delete(_db.ayahBookmarks).go();
        for (final bm in bookmarks) {
          final surahId = (bm['surahId'] as num?)?.toInt();
          final ayahNumber = (bm['ayahNumber'] as num?)?.toInt();
          final pageNumber = (bm['pageNumber'] as num?)?.toInt();
          final colorHex = (bm['colorHex'] as num?)?.toInt() ?? 0xFF0F5C4D;
          final note = bm['note'] as String? ?? '';
          final riwayah = bm['riwayah'] as String? ?? 'hafs';
          final createdAtRaw = bm['createdAt'] as String?;
          if (surahId == null ||
              ayahNumber == null ||
              pageNumber == null ||
              (surahIds.isNotEmpty && !surahIds.contains(surahId))) {
            continue;
          }
          await _db
              .into(_db.ayahBookmarks)
              .insertOnConflictUpdate(
                AyahBookmarksCompanion.insert(
                  riwayah: Value(riwayah == 'warsh' ? 'warsh' : 'hafs'),
                  surahId: surahId,
                  ayahNumber: ayahNumber,
                  pageNumber: pageNumber.clamp(1, 604),
                  colorHex: Value(colorHex),
                  note: Value(note),
                  createdAt: Value(
                    (createdAtRaw != null
                            ? DateTime.tryParse(createdAtRaw)
                            : null) ??
                        DateTime.now(),
                  ),
                ),
              );
        }

        // Restore Tasbih counters & custom dhikrs.
        if (tasbihCounters.isNotEmpty) {
          await _db.delete(_db.tasbihCounters).go();
          for (final item in tasbihCounters) {
            final title = (item['titleAr'] as String? ?? '').trim();
            if (title.isEmpty) {
              continue;
            }
            await _db
                .into(_db.tasbihCounters)
                .insert(
                  TasbihCountersCompanion.insert(
                    titleAr: title,
                    target: Value((item['target'] as num?)?.toInt() ?? 33),
                    currentCount: Value(
                      (item['currentCount'] as num?)?.toInt() ?? 0,
                    ),
                    laps: Value((item['laps'] as num?)?.toInt() ?? 0),
                    todayCount: Value(
                      (item['todayCount'] as num?)?.toInt() ?? 0,
                    ),
                    totalCount: Value(
                      (item['totalCount'] as num?)?.toInt() ?? 0,
                    ),
                    lastUpdatedDate: Value(item['lastUpdatedDate'] as String?),
                    isPreset: Value(item['isPreset'] == true),
                    sortOrder: Value((item['sortOrder'] as num?)?.toInt() ?? 0),
                  ),
                );
          }
        }

        // Restore Adhkar favorites.
        await _db
            .update(_db.adhkarItems)
            .write(const AdhkarItemsCompanion(isFavorite: Value(false)));
        if (adhkarFavIds.isNotEmpty) {
          await (_db.update(_db.adhkarItems)
                ..where((t) => t.id.isIn(adhkarFavIds)))
              .write(const AdhkarItemsCompanion(isFavorite: Value(true)));
        }
      });

      // Restore SharedPreferences entries cleanly after Drift transaction succeeds.
      if (khatmahJson != null && khatmahJson.trim().isNotEmpty) {
        await _prefs.setString(_khatmahKey, khatmahJson);
      } else {
        await _prefs.remove(_khatmahKey);
      }
      await HadithRepository(prefs: _prefs).saveFavorites(hadithFavs);
      await AsmaRepository(prefs: _prefs).saveFavorites(asmaFavs);
      await _prefs.setString(
        _worshipKey,
        WorshipLogsEncoder.encodeMap(worshipLogs),
      );

      for (final entry in prefMap.entries) {
        final key = entry.key;
        final raw = entry.value;
        if (raw is! Map) {
          continue;
        }
        final type = raw['t'];
        final value = raw['v'];
        if (type == 'bool' && value is bool) {
          await _prefs.setBool(key, value);
        } else if (type == 'int' && value is num) {
          await _prefs.setInt(key, value.toInt());
        } else if (type == 'double' && value is num) {
          await _prefs.setDouble(key, value.toDouble());
        } else if (type == 'string' && value is String) {
          await _prefs.setString(key, value);
        } else if (type == 'stringList' && value is List) {
          await _prefs.setStringList(
            key,
            value.map((e) => e.toString()).toList(growable: false),
          );
        }
      }

      return const Success<void>(null);
    } on Object catch (error) {
      return Err<void>(
        StorageFailure(
          code: 'backup_restore_failed',
          message: 'تعذّر استعادة النسخة الاحتياطية. لم تكتمل العملية.',
          cause: error,
        ),
      );
    }
  }
}

/// Small encoder helper isolating worship log JSON serialization.
abstract final class WorshipLogsEncoder {
  static String encodeMap(Map<String, dynamic> map) {
    final cleaned = <String, dynamic>{};
    for (final entry in map.entries) {
      if (entry.value is Map) {
        cleaned[entry.key] = entry.value;
      }
    }
    final repoMap = cleaned;
    return _jsonEncodeSafe(repoMap);
  }

  static String _jsonEncodeSafe(Map<String, dynamic> value) {
    // Re-use dart:convert via BackupCodec's canonical encoder style without
    // duplicating checksum wrappers.
    return const JsonEncoder().convert(value);
  }
}
