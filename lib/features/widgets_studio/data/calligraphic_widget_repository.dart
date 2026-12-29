import 'package:shared_preferences/shared_preferences.dart';

import '../domain/calligraphic_widget_entities.dart';

/// Persists Phase 26 calligraphic transparent widget settings locally in
/// [SharedPreferences] (automatically covered by BackupService export/restore).
final class CalligraphicWidgetRepository {
  const CalligraphicWidgetRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String storageKey = 'calligraphic_widget_config_v1';

  CalligraphicWidgetConfig load() =>
      CalligraphicWidgetConfig.fromEncodedJson(_prefs.getString(storageKey));

  Future<void> save(CalligraphicWidgetConfig config) async {
    await _prefs.setString(storageKey, config.toEncodedJson());
  }
}
