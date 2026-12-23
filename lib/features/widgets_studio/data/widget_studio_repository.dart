import 'package:shared_preferences/shared_preferences.dart';

import '../domain/widget_style_entities.dart';

/// Persists home screen widget customization settings in `SharedPreferences`
/// so Backup & Restore includes them automatically.
final class WidgetStudioRepository {
  const WidgetStudioRepository(this._prefs);

  static const String prefsKey = 'widget_style_config_v1';
  final SharedPreferences _prefs;

  WidgetStyleConfig load() {
    return WidgetStyleConfig.fromEncodedJson(_prefs.getString(prefsKey));
  }

  Future<void> save(WidgetStyleConfig config) async {
    await _prefs.setString(prefsKey, config.toEncodedJson());
  }
}
