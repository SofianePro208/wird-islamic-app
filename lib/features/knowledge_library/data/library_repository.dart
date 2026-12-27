import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/library_entities.dart';

KnowledgeLibraryData _parseLibraryBundle(List<String> results) {
  return KnowledgeLibraryData(
    seerahParts: KnowledgeLibraryData.parseSeerah(results[0]),
    prophets: KnowledgeLibraryData.parseProphetStories(results[1]),
    fiqhCategories: KnowledgeLibraryData.mergeWorshipFiqh(
      salahGuideJson: results[2],
      fiqhJson: results[3],
    ),
  );
}

/// Offline repository loading verified Seerah, Prophet Stories, Salah Guide,
/// and Fiqh JSON assets lazily off the UI thread via [compute], cached once
/// in memory, and persisting reading position & favorites in [SharedPreferences].
final class LibraryRepository {
  LibraryRepository(this._prefs, {AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String favoritesKey = 'library_favorites_v1';
  static const String lastSeerahChapterKey = 'library_last_seerah_v1';

  final SharedPreferences _prefs;
  final AssetBundle _bundle;
  KnowledgeLibraryData? _cache;
  Future<KnowledgeLibraryData>? _inFlight;

  Future<KnowledgeLibraryData> loadAll() async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<KnowledgeLibraryData> _loadAndParse() async {
    final results = await Future.wait<String>(<Future<String>>[
      _bundle.loadString('assets/data/seerah.json'),
      _bundle.loadString('assets/data/prophet_stories.json'),
      _bundle.loadString('assets/data/salah_guide.json'),
      _bundle.loadString('assets/data/fiqh.json'),
    ]);
    final data = await compute(_parseLibraryBundle, results);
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
