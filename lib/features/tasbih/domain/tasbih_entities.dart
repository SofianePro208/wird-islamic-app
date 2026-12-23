import 'package:flutter/foundation.dart';

/// Persisted electronic Tasbih counter entity supporting presets, custom
/// formulas, finite goals (`33`/`99`/`100`), or open counting (`target == 0`).
@immutable
final class TasbihCounterModel {
  const TasbihCounterModel({
    required this.id,
    required this.titleAr,
    required this.target,
    required this.currentCount,
    required this.laps,
    required this.todayCount,
    required this.totalCount,
    required this.isPreset,
    required this.sortOrder,
  });

  final int id;
  final String titleAr;

  /// `0` means open/unlimited counting without auto-wrapping laps.
  final int target;
  final int currentCount;
  final int laps;
  final int todayCount;
  final int totalCount;
  final bool isPreset;
  final int sortOrder;

  bool get isOpenGoal => target <= 0;

  double get progress =>
      isOpenGoal ? 0.0 : (currentCount / target).clamp(0.0, 1.0);

  static const List<int> supportedTargets = [33, 99, 100, 0];

  static const List<({String titleAr, int target})> defaultPresets = [
    (titleAr: 'سُبْحَانَ اللَّهِ', target: 33),
    (titleAr: 'الْحَمْدُ لِلَّهِ', target: 33),
    (titleAr: 'اللَّهُ أَكْبَرُ', target: 33),
    (titleAr: 'لَا إِلَهَ إِلَّا اللَّهُ', target: 100),
    (titleAr: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ', target: 100),
    (
      titleAr: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      target: 100,
    ),
  ];
}

/// Outcome returned after incrementing a Tasbih counter by one tap.
@immutable
final class TasbihTapResult {
  const TasbihTapResult({required this.counter, required this.reachedTarget});

  final TasbihCounterModel counter;
  final bool reachedTarget;
}
