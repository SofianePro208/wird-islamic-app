import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/world_location_entities.dart';

/// Offline repository reading `assets/data/world_locations.json` (250 countries,
/// 5,348 Admin-1 states/provinces including all 58 audited Algerian wilayas).
///
/// Lazy-loaded on first demand, parsed off the UI thread via [compute], and
/// cached in memory for the lifetime of the app session.
final class WorldLocationsRepository {
  WorldLocationsRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String assetPath = 'assets/data/world_locations.json';

  final AssetBundle _bundle;
  List<WorldCountryEntry>? _cache;
  Future<List<WorldCountryEntry>>? _inFlight;

  Future<List<WorldCountryEntry>> loadCountries() async {
    final existing = _cache;
    if (existing != null) {
      return existing;
    }
    return _inFlight ??= _loadAndParse().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<List<WorldCountryEntry>> _loadAndParse() async {
    final raw = await _bundle.loadString(assetPath);
    final parsed = await compute(parseCompactJson, raw);
    _cache = parsed;
    return parsed;
  }

  static List<WorldCountryEntry> parseCompactJson(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawCountries =
        decoded['countries'] as List<dynamic>? ?? const <dynamic>[];
    final result = <WorldCountryEntry>[
      for (final raw in rawCountries)
        if (raw is Map<String, dynamic>) WorldCountryEntry.fromCompactJson(raw),
    ];
    return List<WorldCountryEntry>.unmodifiable(result);
  }
}

final worldLocationsRepositoryProvider = Provider<WorldLocationsRepository>((
  ref,
) {
  return WorldLocationsRepository();
});

final worldCountriesProvider = FutureProvider<List<WorldCountryEntry>>((ref) {
  return ref.watch(worldLocationsRepositoryProvider).loadCountries();
});
