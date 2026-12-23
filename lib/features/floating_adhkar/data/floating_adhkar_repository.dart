import 'package:shared_preferences/shared_preferences.dart';

import '../domain/floating_adhkar_entities.dart';

/// Persists floating adhkar configuration locally inside `SharedPreferences`
/// so Backup & Restore captures it automatically.
final class FloatingAdhkarRepository {
  const FloatingAdhkarRepository(this._prefs);

  static const String prefsKey = 'floating_adhkar_config_v1';
  final SharedPreferences _prefs;

  FloatingAdhkarConfig load() {
    return FloatingAdhkarConfig.fromEncodedJson(_prefs.getString(prefsKey));
  }

  Future<void> save(FloatingAdhkarConfig config) async {
    await _prefs.setString(prefsKey, config.toEncodedJson());
  }
}
