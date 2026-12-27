import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ramadan_entities.dart';

/// Persists Ramadan preferences and 30-day worship logs in [SharedPreferences]
/// (automatically included in Backup/Restore).
final class RamadanRepository {
  const RamadanRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String prefsKey = 'ramadan_prefs_v1';
  static const String logsKey = 'ramadan_logs_v1';

  RamadanPrefs loadPrefs() {
    final raw = _prefs.getString(prefsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const RamadanPrefs();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return RamadanPrefs.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      // Safe fallback.
    }
    return const RamadanPrefs();
  }

  Future<void> savePrefs(RamadanPrefs prefs) async {
    await _prefs.setString(prefsKey, jsonEncode(prefs.toJson()));
  }

  Map<int, RamadanDayLog> loadLogs(int hijriYear) {
    final allYears = _loadAllYearMaps();
    final yearMap = allYears['$hijriYear'];
    if (yearMap == null) return <int, RamadanDayLog>{};
    final result = <int, RamadanDayLog>{};
    for (final entry in yearMap.entries) {
      final day = int.tryParse(entry.key);
      if (day != null && entry.value is Map) {
        result[day] = RamadanDayLog.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return result;
  }

  Future<void> saveLogs(int hijriYear, Map<int, RamadanDayLog> logs) async {
    final allYears = _loadAllYearMaps();
    allYears['$hijriYear'] = {
      for (final entry in logs.entries)
        entry.key.toString(): entry.value.toJson(),
    };
    await _prefs.setString(logsKey, jsonEncode(allYears));
  }

  Map<String, Map<String, dynamic>> _loadAllYearMaps() {
    final raw = _prefs.getString(logsKey);
    if (raw == null || raw.trim().isEmpty) {
      return <String, Map<String, dynamic>>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, Map<String, dynamic>>{};
        for (final entry in decoded.entries) {
          if (entry.value is Map) {
            result[entry.key.toString()] = Map<String, dynamic>.from(
              entry.value as Map,
            );
          }
        }
        return result;
      }
    } on Object {
      // Safe fallback if corrupt.
    }
    return <String, Map<String, dynamic>>{};
  }
}
