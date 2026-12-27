import 'package:shared_preferences/shared_preferences.dart';

import '../domain/kids_entities.dart';

/// Persists Muslim Child Corner progress in [SharedPreferences] so stars,
/// badges, and completed surahs are automatically captured by Backup/Restore.
final class KidsRepository {
  const KidsRepository(this._prefs);

  static const String storageKey = 'kids_corner_progress_v1';
  static const String selectedReciterKey = 'kids_muallim_reciter_v1';

  final SharedPreferences _prefs;

  KidsProgress loadProgress() {
    return KidsProgress.fromJsonString(_prefs.getString(storageKey));
  }

  Future<void> saveProgress(KidsProgress progress) async {
    await _prefs.setString(storageKey, progress.toJsonString());
  }

  String loadSelectedReciterId() {
    final saved = _prefs.getString(selectedReciterKey);
    if (saved == null || saved.isEmpty) {
      return KidsMuallimCatalog.reciters.first.id;
    }
    return KidsMuallimCatalog.byId(saved).id;
  }

  Future<void> saveSelectedReciterId(String reciterId) async {
    await _prefs.setString(selectedReciterKey, reciterId);
  }
}
