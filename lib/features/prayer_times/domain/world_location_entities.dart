import 'package:flutter/foundation.dart';

import '../../../core/storage/user_preferences.dart';
import '../../../core/utils/arabic_normalizer.dart';
import 'prayer_entities.dart';

/// Single first-level administrative division (wilaya, governorate, state, region)
/// bundled inside `assets/data/world_locations.json` for 100% offline prayer & Qibla.
@immutable
final class WorldStateEntry {
  const WorldStateEntry({
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.latitude,
    required this.longitude,
    required this.timezoneId,
    required this.countryIso2,
    required this.countryNameAr,
    required this.countryNameEn,
    required this.countryFlag,
    required this.suggestedMethod,
  });

  final String code;
  final String nameAr;
  final String nameEn;
  final double latitude;
  final double longitude;
  final String timezoneId;
  final String countryIso2;
  final String countryNameAr;
  final String countryNameEn;
  final String countryFlag;
  final CalculationMethodId suggestedMethod;

  bool matchesNormalized(String normalizedQuery, String westernCodeQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    if (ArabicNormalizer.normalizeForSearch(nameAr).contains(normalizedQuery)) {
      return true;
    }
    if (nameEn.toLowerCase().contains(normalizedQuery)) {
      return true;
    }
    if (code.isNotEmpty &&
        westernCodeQuery.isNotEmpty &&
        code.toLowerCase().contains(westernCodeQuery.toLowerCase())) {
      return true;
    }
    return false;
  }

  CityLocation toCityLocation() {
    final safeCode = code.isNotEmpty ? code : '';
    return CityLocation(
      id: '${countryIso2.toLowerCase()}-${safeCode.isNotEmpty ? safeCode.toLowerCase() : nameEn.toLowerCase().replaceAll(' ', '_')}',
      code: countryIso2 == 'DZ' ? safeCode : '',
      nameAr: nameAr,
      countryAr: countryNameAr,
      latitude: latitude,
      longitude: longitude,
      timezoneId: timezoneId,
      suggestedMethod: suggestedMethod,
    );
  }
}

/// Country record containing all Admin-1 states/provinces (never empty).
@immutable
final class WorldCountryEntry {
  const WorldCountryEntry({
    required this.iso2,
    required this.nameAr,
    required this.nameEn,
    required this.flag,
    required this.isArab,
    required this.suggestedMethod,
    required this.states,
  });

  factory WorldCountryEntry.fromCompactJson(Map<String, dynamic> json) {
    final iso2 = ((json['c'] as String?) ?? '').toUpperCase();
    final nameAr = ((json['na'] as String?) ?? '').trim();
    final nameEn = ((json['ne'] as String?) ?? nameAr).trim();
    final flag = ((json['f'] as String?) ?? '').trim();
    final isArab = (json['a'] as num?)?.toInt() == 1;
    final method = CalculationMethodId.fromKey(json['m'] as String?);
    final rawStates = json['s'] as List<dynamic>? ?? const <dynamic>[];
    final states = <WorldStateEntry>[
      for (final raw in rawStates)
        if (raw is Map<String, dynamic>)
          WorldStateEntry(
            code: ((raw['k'] as String?) ?? '').trim(),
            nameAr: ((raw['na'] as String?) ?? '').trim(),
            nameEn: ((raw['ne'] as String?) ?? '').trim(),
            latitude: (raw['la'] as num?)?.toDouble() ?? 0.0,
            longitude: (raw['lo'] as num?)?.toDouble() ?? 0.0,
            timezoneId: ((raw['tz'] as String?) ?? 'UTC').trim(),
            countryIso2: iso2,
            countryNameAr: nameAr,
            countryNameEn: nameEn,
            countryFlag: flag,
            suggestedMethod: method,
          ),
    ];
    return WorldCountryEntry(
      iso2: iso2,
      nameAr: nameAr,
      nameEn: nameEn,
      flag: flag,
      isArab: isArab,
      suggestedMethod: method,
      states: List<WorldStateEntry>.unmodifiable(states),
    );
  }

  final String iso2;
  final String nameAr;
  final String nameEn;
  final String flag;
  final bool isArab;
  final CalculationMethodId suggestedMethod;
  final List<WorldStateEntry> states;

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    return ArabicNormalizer.normalizeForSearch(nameAr)
            .contains(normalizedQuery) ||
        nameEn.toLowerCase().contains(normalizedQuery) ||
        iso2.toLowerCase() == normalizedQuery;
  }
}
