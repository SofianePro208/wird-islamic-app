import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/asma_entities.dart';

List<AllahName>? _parseAsmaJson(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    return null;
  }
  return List<AllahName>.unmodifiable(
    decoded.map((e) => AllahName.fromJson(e as Map<String, dynamic>)),
  );
}

/// Offline repository for the 99 Names of Allah backed by
/// `assets/data/asma_allah.json` and [SharedPreferences] favorites.
final class AsmaRepository {
  AsmaRepository({required this._prefs, AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/data/asma_allah.json';
  static const String _favoritesKey = 'asma_favorite_ids';

  final SharedPreferences _prefs;
  final AssetBundle _assetBundle;
  List<AllahName>? _cached;
  Future<Result<List<AllahName>>>? _inFlight;

  Future<Result<List<AllahName>>> loadAll() async {
    final existing = _cached;
    if (existing != null) {
      return Success(existing);
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<Result<List<AllahName>>> _loadAndParse() async {
    try {
      final raw = await _assetBundle.loadString(assetPath);
      final items = await compute(_parseAsmaJson, raw);
      if (items == null) {
        return const Err(
          StorageFailure(message: 'تعذّر قراءة ملف أسماء الله الحسنى.'),
        );
      }
      _cached = items;
      return Success(items);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'تعذّر تحميل أسماء الله الحسنى محلياً.',
          cause: error,
        ),
      );
    }
  }

  /// Instant Arabic-normalized search & filter across name, meaning,
  /// reflection, and numeric index.
  static List<AllahName> filter({
    required List<AllahName> names,
    required String query,
    Set<int> favorites = const <int>{},
    AsmaFilterMode mode = AsmaFilterMode.all,
  }) {
    final trimmed = query.trim();
    final western = ArabicNormalizer.toWesternDigits(trimmed);
    final numericQuery = int.tryParse(western);
    final normalizedQuery = ArabicNormalizer.normalizeForSearch(trimmed);

    return names
        .where((item) {
          switch (mode) {
            case AsmaFilterMode.all:
              break;
            case AsmaFilterMode.favorites:
              if (!favorites.contains(item.id)) {
                return false;
              }
            case AsmaFilterMode.withEvidence:
              if (!item.hasQuranEvidence) {
                return false;
              }
          }
          if (trimmed.isEmpty) {
            return true;
          }
          if (numericQuery != null && item.id == numericQuery) {
            return true;
          }
          if (normalizedQuery.isEmpty) {
            return true;
          }
          final haystack = ArabicNormalizer.normalizeForSearch(
            '${item.name} ${item.nameArabic} ${item.meaning} ${item.reflection}',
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
