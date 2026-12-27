import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/library_entities.dart';

/// Offline repository loading verified Seerah, Prophet Stories, Salah Guide,
/// and Fiqh JSON assets once and persisting reading position & favorites in
/// [SharedPreferences] (auto-included in Backup/Restore).
final class LibraryRepository {
  LibraryRepository(this._prefs);

  static const String favoritesKey = 'library_favorites_v1';
  static const String lastSeerahChapterKey = 'library_last_seerah_v1';

  final SharedPreferences _prefs;
  KnowledgeLibraryData? _cache;

  Future<KnowledgeLibraryData> loadAll() async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }
    final results = await Future.wait<String>(<Future<String>>[
      rootBundle.loadString('assets/data/seerah.json'),
      rootBundle.loadString('assets/data/prophet_stories.json'),
      rootBundle.loadString('assets/data/salah_guide.json'),
      rootBundle.loadString('assets/data/fiqh.json'),
    ]);
    final data = KnowledgeLibraryData(
      seerahParts: KnowledgeLibraryData.parseSeerah(results[0]),
      prophets: KnowledgeLibraryData.parseProphetStories(results[1]),
      fiqhCategories: KnowledgeLibraryData.mergeWorshipFiqh(
        salahGuideJson: results[2],
        fiqhJson: results[3],
      ),
    );
    _cache = data;
    return data;
  }

  Set<String> loadFavorites() {
    final list = _prefs.getStringList(favoritesKey) ?? const <String>[];
    return Set<String>.unmodifiable(list);
  }

  Future<void> saveFavorites(Set<String> favKeys) async {
    final sorted = favKeys.toList()..sort();
    await _prefs.setStringList(favoritesKey, sorted);
  }

  String? loadLastSeerahChapterId() {
    final raw = _prefs.getString(lastSeerahChapterKey);
    return (raw == null || raw.trim().isEmpty) ? null : raw.trim();
  }

  Future<void> saveLastSeerahChapterId(String chapterId) async {
    await _prefs.setString(lastSeerahChapterKey, chapterId);
  }
}
