import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/hadith_entities.dart';

List<NawawiHadith>? _parseHadithJson(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    return null;
  }
  return List<NawawiHadith>.unmodifiable(
    decoded.map((e) => NawawiHadith.fromJson(e as Map<String, dynamic>)),
  );
}

/// Offline repository backed by `assets/data/nawawi_40.json` and
/// [SharedPreferences] for favorite hadith persistence.
final class HadithRepository {
  HadithRepository({required this._prefs, AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/data/nawawi_40.json';
  static const String _favoritesKey = 'nawawi_favorite_ids';

  final SharedPreferences _prefs;
  final AssetBundle _assetBundle;
  List<NawawiHadith>? _cached;
  Future<Result<List<NawawiHadith>>>? _inFlight;

  Future<Result<List<NawawiHadith>>> loadAll() async {
    final existing = _cached;
    if (existing != null) {
      return Success(existing);
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<Result<List<NawawiHadith>>> _loadAndParse() async {
    try {
      final raw = await _assetBundle.loadString(assetPath);
      final items = await compute(_parseHadithJson, raw);
      if (items == null) {
        return const Err(
          StorageFailure(message: 'تعذّر قراءة ملف الأحاديث الأربعين النووية.'),
        );
      }
      _cached = items;
      return Success(items);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'تعذّر تحميل أحاديث الأربعين النووية محلياً.',
          cause: error,
        ),
      );
    }
  }

  /// Performs instant Arabic-normalized search across title, matn, narrator,
  /// source, benefits, and hadith number.
  static List<NawawiHadith> filter({
    required List<NawawiHadith> hadiths,
    required String query,
    Set<int> favorites = const <int>{},
    bool favoritesOnly = false,
  }) {
    final trimmed = query.trim();
    final western = ArabicNormalizer.toWesternDigits(trimmed);
    final numericQuery = int.tryParse(western);
    final normalizedQuery = ArabicNormalizer.normalizeForSearch(trimmed);

    return hadiths
        .where((h) {
          if (favoritesOnly && !favorites.contains(h.id)) {
            return false;
          }
          if (trimmed.isEmpty) {
            return true;
          }
          if (numericQuery != null && h.id == numericQuery) {
            return true;
          }
          if (normalizedQuery.isEmpty) {
            return true;
          }
          final haystack = ArabicNormalizer.normalizeForSearch(
            '${h.title} ${h.text} ${h.narrator} ${h.source} ${h.benefits.join(' ')}',
          );
          return haystack.contains(normalizedQuery);
        })
        .toList(growable: false);
  }

  Set<int> loadFavorites() {
    final stored = _prefs.getStringList(_favoritesKey);
    if (stored == null) {
      return <int>{};
    }
    return stored.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> saveFavorites(Set<int> ids) async {
    final sorted = ids.toList()..sort();
    await _prefs.setStringList(
      _favoritesKey,
      sorted.map((id) => id.toString()).toList(growable: false),
    );
  }
}
