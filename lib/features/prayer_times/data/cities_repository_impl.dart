import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../core/utils/arabic_normalizer.dart';
import '../domain/prayer_entities.dart';
import '../domain/prayer_repositories.dart';

/// Offline repository reading bundled Algerian wilayas and world cities from
/// `assets/data/cities.json`.
final class AssetCitiesRepository implements CitiesRepository {
  AssetCitiesRepository({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AssetBundle _assetBundle;
  List<CityLocation>? _cache;

  static const String assetPath = 'assets/data/cities.json';

  @override
  Future<List<CityLocation>> loadAll() async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }
    final raw = await _assetBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    final cities = decoded
        .map(
          (item) =>
              CityLocation.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false);
    _cache = cities;
    return cities;
  }

  @override
  Future<List<CityLocation>> search(String query) async {
    final all = await loadAll();
    final trimmed = ArabicNormalizer.normalizeForSearch(query);
    if (trimmed.isEmpty) {
      return all;
    }
    final westernQuery = ArabicNormalizer.toWesternDigits(query.trim());

    return all
        .where((city) {
          final nameNorm = ArabicNormalizer.normalizeForSearch(city.nameAr);
          final countryNorm = ArabicNormalizer.normalizeForSearch(
            city.countryAr,
          );
          return nameNorm.contains(trimmed) ||
              countryNorm.contains(trimmed) ||
              (city.code.isNotEmpty && city.code.contains(westernQuery));
        })
        .toList(growable: false);
  }

  @override
  Future<CityLocation?> findNearest({
    required double latitude,
    required double longitude,
  }) async {
    final all = await loadAll();
    if (all.isEmpty) {
      return null;
    }
    CityLocation? closest;
    var bestDistanceKm = double.infinity;

    for (final city in all) {
      final distance = haversineDistanceKm(
        latitude,
        longitude,
        city.latitude,
        city.longitude,
      );
      if (distance < bestDistanceKm) {
        bestDistanceKm = distance;
        closest = city;
      }
    }
    return closest;
  }

  /// Great-circle distance in kilometers between two geographic coordinates.
  static double haversineDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final rLat1 = _toRadians(lat1);
    final rLat2 = _toRadians(lat2);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;
}
