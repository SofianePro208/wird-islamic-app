import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/qada_entities.dart';

/// Persists Qada fasting and prayer makeup records in [SharedPreferences]
/// (automatically covered by Backup/Restore).
final class QadaRepository {
  const QadaRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String storageKey = 'qada_tracker_v1';

  QadaState load() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const QadaState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return QadaState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      // Safe fallback on corrupt JSON.
    }
    return const QadaState();
  }

  Future<void> save(QadaState state) async {
    await _prefs.setString(storageKey, jsonEncode(state.toJson()));
  }
}
