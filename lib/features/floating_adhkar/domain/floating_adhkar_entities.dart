import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Screen vertical placement for the floating Dhikr overlay card.
enum FloatingDhikrPosition {
  top('أعلى الشاشة'),
  center('وسط الشاشة'),
  bottom('أسفل الشاشة');

  const FloatingDhikrPosition(this.labelAr);
  final String labelAr;

  static FloatingDhikrPosition fromKey(String? key) {
    return FloatingDhikrPosition.values.firstWhere(
      (value) => value.name == key,
      orElse: () => FloatingDhikrPosition.top,
    );
  }
}

/// Curated offline remembrance categories offered in the floating overlay.
enum FloatingDhikrCategory {
  tasbih('تسبيح'),
  istighfar('استغفار'),
  salawat('صلاة على النبي ﷺ'),
  varied('أذكار منوعة');

  const FloatingDhikrCategory(this.labelAr);
  final String labelAr;

  static FloatingDhikrCategory? fromKey(String? key) {
    for (final value in FloatingDhikrCategory.values) {
      if (value.name == key) {
        return value;
      }
    }
    return null;
  }
}

/// Single curated authentic remembrance entry for floating overlay & widget rotation.
@immutable
final class FloatingDhikrEntry {
  const FloatingDhikrEntry({
    required this.category,
    required this.text,
    required this.source,
  });

  final FloatingDhikrCategory category;
  final String text;
  final String source;

  Map<String, String> toJson() => <String, String>{
    'category': category.name,
    'categoryAr': category.labelAr,
    'text': text,
    'source': source,
  };
}

/// Supported periodic intervals (minutes) requested for floating adhkar.
const List<int> kFloatingDhikrIntervals = <int>[5, 10, 15, 30, 60];

/// Curated authentic offline Dhikr pool spanning all 4 categories.
const List<FloatingDhikrEntry> kDefaultFloatingDhikrPool = <FloatingDhikrEntry>[
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.tasbih,
    text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
    source: 'متفق عليه',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.tasbih,
    text: 'سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ',
    source: 'صحيح مسلم',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.tasbih,
    text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    source: 'متفق عليه',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.tasbih,
    text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
    source: 'متفق عليه',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.istighfar,
    text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
    source: 'صحيح البخاري',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.istighfar,
    text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ',
    source: 'أبو داود والترمذي',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.istighfar,
    text: 'رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ',
    source: 'أبو داود والترمذي',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.istighfar,
    text:
        'لَا إِلَهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
    source: 'الأنبياء: 87',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.salawat,
    text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
    source: 'صحيح مسلم',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.salawat,
    text: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ',
    source: 'متفق عليه',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.salawat,
    text: 'صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ — مَنْ صَلَّى عَلَيَّ صَلَاةً صَلَّى اللَّهُ عَلَيْهِ بِهَا عَشْرًا',
    source: 'صحيح مسلم',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.varied,
    text: 'حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ',
    source: 'آل عمران: 173',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.varied,
    text: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ',
    source: 'أبو داود وابن ماجه',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.varied,
    text: 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
    source: 'الترمذي',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.varied,
    text: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ',
    source: 'أبو داود والنسائي',
  ),
  FloatingDhikrEntry(
    category: FloatingDhikrCategory.varied,
    text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    source: 'البقرة: 201',
  ),
];

/// Immutable configuration for Android's periodic floating Dhikr overlay.
@immutable
final class FloatingAdhkarConfig {
  const FloatingAdhkarConfig({
    this.enabled = false,
    this.intervalMinutes = 15,
    this.durationSeconds = 8,
    this.position = FloatingDhikrPosition.top,
    this.fontScale = 1.0,
    this.opacity = 0.94,
    this.categories = const <FloatingDhikrCategory>{
      FloatingDhikrCategory.tasbih,
      FloatingDhikrCategory.istighfar,
      FloatingDhikrCategory.salawat,
      FloatingDhikrCategory.varied,
    },
    this.quietHoursEnabled = true,
    this.quietStartMinutes = 23 * 60,
    this.quietEndMinutes = 6 * 60,
  });

  final bool enabled;
  final int intervalMinutes;
  final int durationSeconds;
  final FloatingDhikrPosition position;
  final double fontScale;
  final double opacity;
  final Set<FloatingDhikrCategory> categories;
  final bool quietHoursEnabled;

  /// Minutes since midnight (`0..1439`). Default `23:00` (`1380`).
  final int quietStartMinutes;

  /// Minutes since midnight (`0..1439`). Default `06:00` (`360`).
  final int quietEndMinutes;

  /// Returns `true` when [minuteOfDay] (`0..1439`) falls inside Quiet Hours.
  ///
  /// Handles both same-day windows (e.g. `09:00..12:00`) and midnight-crossing
  /// sleep windows (e.g. `23:00..06:00`). Equal start and end disables pausing.
  bool isWithinQuietHours(int minuteOfDay) {
    if (!quietHoursEnabled) {
      return false;
    }
    final minute = ((minuteOfDay % 1440) + 1440) % 1440;
    final start = ((quietStartMinutes % 1440) + 1440) % 1440;
    final end = ((quietEndMinutes % 1440) + 1440) % 1440;
    if (start == end) {
      return false;
    }
    if (start < end) {
      return minute >= start && minute < end;
    }
    return minute >= start || minute < end;
  }

  /// Convenience wrapper checking a [DateTime]'s local hour and minute.
  bool isQuietAt(DateTime dateTime) =>
      isWithinQuietHours(dateTime.hour * 60 + dateTime.minute);

  /// Computes delay in minutes until the next eligible overlay appearance.
  int nextDelayMinutes(DateTime now) {
    final safeInterval = _normalizeInterval(intervalMinutes);
    final candidate = now.add(Duration(minutes: safeInterval));
    if (!isQuietAt(candidate)) {
      return safeInterval;
    }
    final candidateMinute = candidate.hour * 60 + candidate.minute;
    final end = ((quietEndMinutes % 1440) + 1440) % 1440;
    final untilEnd = end >= candidateMinute
        ? end - candidateMinute
        : (1440 - candidateMinute) + end;
    return safeInterval + untilEnd;
  }

  /// Filters the offline pool by the active categories (always non-empty).
  List<FloatingDhikrEntry> activeEntries() {
    final active = categories.isEmpty
        ? FloatingDhikrCategory.values.toSet()
        : categories;
    final filtered = kDefaultFloatingDhikrPool
        .where((item) => active.contains(item.category))
        .toList(growable: false);
    return filtered.isEmpty ? kDefaultFloatingDhikrPool : filtered;
  }

  FloatingAdhkarConfig copyWith({
    bool? enabled,
    int? intervalMinutes,
    int? durationSeconds,
    FloatingDhikrPosition? position,
    double? fontScale,
    double? opacity,
    Set<FloatingDhikrCategory>? categories,
    bool? quietHoursEnabled,
    int? quietStartMinutes,
    int? quietEndMinutes,
  }) {
    final safeCategories = (categories == null || categories.isEmpty)
        ? (this.categories.isEmpty
              ? FloatingDhikrCategory.values.toSet()
              : this.categories)
        : Set<FloatingDhikrCategory>.unmodifiable(categories);

    return FloatingAdhkarConfig(
      enabled: enabled ?? this.enabled,
      intervalMinutes: _normalizeInterval(
        intervalMinutes ?? this.intervalMinutes,
      ),
      durationSeconds: (durationSeconds ?? this.durationSeconds).clamp(5, 20),
      position: position ?? this.position,
      fontScale: (fontScale ?? this.fontScale).clamp(0.8, 1.4),
      opacity: (opacity ?? this.opacity).clamp(0.4, 1.0),
      categories: safeCategories,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartMinutes: (quietStartMinutes ?? this.quietStartMinutes).clamp(
        0,
        1439,
      ),
      quietEndMinutes: (quietEndMinutes ?? this.quietEndMinutes).clamp(0, 1439),
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'enabled': enabled,
    'intervalMinutes': _normalizeInterval(intervalMinutes),
    'durationSeconds': durationSeconds.clamp(5, 20),
    'position': position.name,
    'fontScale': fontScale.clamp(0.8, 1.4),
    'opacity': opacity.clamp(0.4, 1.0),
    'categories': categories.map((c) => c.name).toList(growable: false),
    'quietHoursEnabled': quietHoursEnabled,
    'quietStartMinutes': quietStartMinutes.clamp(0, 1439),
    'quietEndMinutes': quietEndMinutes.clamp(0, 1439),
  };

  /// Builds the full native Android payload including offline Dhikr entries.
  Map<String, Object> toNativePayload() => <String, Object>{
    ...toJson(),
    'entries': activeEntries().map((e) => e.toJson()).toList(growable: false),
  };

  String toEncodedJson() => jsonEncode(toJson());

  static FloatingAdhkarConfig fromEncodedJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const FloatingAdhkarConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const FloatingAdhkarConfig();
      }
      final rawCats = decoded['categories'];
      final parsedCats = <FloatingDhikrCategory>{};
      if (rawCats is List) {
        for (final item in rawCats) {
          final parsed = FloatingDhikrCategory.fromKey(item?.toString());
          if (parsed != null) {
            parsedCats.add(parsed);
          }
        }
      }
      return FloatingAdhkarConfig(
        enabled: decoded['enabled'] is bool
            ? decoded['enabled'] as bool
            : false,
        intervalMinutes: _normalizeInterval(
          (decoded['intervalMinutes'] as num?)?.toInt() ?? 15,
        ),
        durationSeconds: ((decoded['durationSeconds'] as num?)?.toInt() ?? 8)
            .clamp(5, 20),
        position: FloatingDhikrPosition.fromKey(decoded['position'] as String?),
        fontScale: ((decoded['fontScale'] as num?)?.toDouble() ?? 1.0).clamp(
          0.8,
          1.4,
        ),
        opacity: ((decoded['opacity'] as num?)?.toDouble() ?? 0.94).clamp(
          0.4,
          1.0,
        ),
        categories: parsedCats.isEmpty
            ? FloatingDhikrCategory.values.toSet()
            : Set<FloatingDhikrCategory>.unmodifiable(parsedCats),
        quietHoursEnabled: decoded['quietHoursEnabled'] is bool
            ? decoded['quietHoursEnabled'] as bool
            : true,
        quietStartMinutes:
            ((decoded['quietStartMinutes'] as num?)?.toInt() ?? 23 * 60).clamp(
              0,
              1439,
            ),
        quietEndMinutes:
            ((decoded['quietEndMinutes'] as num?)?.toInt() ?? 6 * 60).clamp(
              0,
              1439,
            ),
      );
    } on Object {
      return const FloatingAdhkarConfig();
    }
  }

  static int _normalizeInterval(int value) {
    if (kFloatingDhikrIntervals.contains(value)) {
      return value;
    }
    return kFloatingDhikrIntervals.reduce(
      (a, b) => (value - a).abs() <= (value - b).abs() ? a : b,
    );
  }

  static String formatMinutesOfDay(int minutesOfDay) {
    final safe = ((minutesOfDay % 1440) + 1440) % 1440;
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }
}
