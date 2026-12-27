import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/world_location_entities.dart';

/// Offline repository reading `assets/data/world_locations.json` (250 countries,
/// 5,348 Admin-1 states/provinces including all 58 audited Algerian wilayas).
final class WorldLocationsRepository {
  static const String assetPath = 'assets/data/world_locations.json';

  List<WorldCountryEntry>? _cache;

  Future<List<WorldCountryEntry>> loadCountries() async {
    final existing = _cache;
    if (existing != null) {
      return existing;
    }
    final raw = await rootBundle.loadString(assetPath);
    final parsed = parseCompactJson(raw);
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
