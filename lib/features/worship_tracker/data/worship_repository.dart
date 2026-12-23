import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/worship_entities.dart';

/// Persists private daily worship logs offline in [SharedPreferences] with safe
/// recovery from malformed JSON and atomic bulk replacement for Backup/Restore.
final class WorshipRepository {
  WorshipRepository(this._prefs);

  static const String storageKey = 'worship_tracker_logs_v1';

  final SharedPreferences _prefs;

  Map<String, DailyWorshipLog> loadAll() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, DailyWorshipLog>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, DailyWorshipLog>{};
      }
      final result = <String, DailyWorshipLog>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map<String, dynamic>) {
          result[entry.key] = DailyWorshipLog.fromJson(
            entry.key,
            entry.value as Map<String, dynamic>,
          );
        }
      }
      return result;
    } on Object {
      return <String, DailyWorshipLog>{};
    }
  }

  Future<void> saveAll(Map<String, DailyWorshipLog> logs) async {
    final map = <String, dynamic>{
      for (final entry in logs.entries)
        if (entry.value.hasAnyActivity) entry.key: entry.value.toJson(),
    };
    await _prefs.setString(storageKey, jsonEncode(map));
  }
}
