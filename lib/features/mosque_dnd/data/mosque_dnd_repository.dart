import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/mosque_dnd_entities.dart';

/// Persists Mosque Auto-Silent configuration inside `SharedPreferences`
/// so Backup & Restore captures it automatically.
final class MosqueDndRepository {
  const MosqueDndRepository(this._prefs);

  static const String storageKey = 'mosque_dnd_config_v1';
  final SharedPreferences _prefs;

  MosqueDndConfig load() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const MosqueDndConfig();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return MosqueDndConfig.fromJson(map);
    } on Object {
      return const MosqueDndConfig();
    }
  }

  Future<void> save(MosqueDndConfig config) async {
    await _prefs.setString(storageKey, config.toJsonString());
  }
}
