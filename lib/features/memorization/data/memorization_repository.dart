import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/sm2_entities.dart';

/// Persists memorized Surah SM-2 schedules and reminder preferences in
/// [SharedPreferences] so they are automatically included in Backup/Restore.
final class MemorizationRepository {
  const MemorizationRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String storageKey = 'memorization_sm2_v1';
  static const String prefsKey = 'memorization_review_prefs_v1';

  Map<int, SurahReviewItem> loadItems() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return <int, SurahReviewItem>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return <int, SurahReviewItem>{};
      }
      final result = <int, SurahReviewItem>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          final item = SurahReviewItem.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          result[item.surahId] = item;
        }
      }
      return result;
    } on Object {
      return <int, SurahReviewItem>{};
    }
  }

  Future<void> saveItems(Map<int, SurahReviewItem> items) async {
    final map = <String, dynamic>{
      for (final entry in items.entries)
        entry.key.toString(): entry.value.toJson(),
    };
    await _prefs.setString(storageKey, jsonEncode(map));
  }

  MemorizationReviewPrefs loadPrefs() {
    final raw = _prefs.getString(prefsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const MemorizationReviewPrefs();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return MemorizationReviewPrefs.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } on Object {
      // Safe fallback to defaults if corrupt.
    }
    return const MemorizationReviewPrefs();
  }

  Future<void> savePrefs(MemorizationReviewPrefs prefs) async {
    await _prefs.setString(prefsKey, jsonEncode(prefs.toJson()));
  }
}
