import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ordered step in the Umrah guide.
@immutable
final class UmrahStep {
  const UmrahStep({
    required this.id,
    required this.step,
    required this.title,
    required this.summary,
    required this.dua,
    required this.tip,
  });

  factory UmrahStep.fromJson(Map<String, dynamic> json) => UmrahStep(
    id: (json['id'] as String).trim(),
    step: (json['step'] as num).toInt(),
    title: (json['title'] as String).trim(),
    summary: (json['summary'] as String).trim(),
    dua: (json['dua'] as String).trim(),
    tip: (json['tip'] as String? ?? '').trim(),
  );

  final String id;
  final int step;
  final String title;
  final String summary;
  final String dua;
  final String tip;
}

/// Ordered day card in the Hajj guide.
@immutable
final class HajjDayCard {
  const HajjDayCard({
    required this.id,
    required this.dayLabel,
    required this.title,
    required this.summary,
    required this.dua,
  });

  factory HajjDayCard.fromJson(Map<String, dynamic> json) => HajjDayCard(
    id: (json['id'] as String).trim(),
    dayLabel: (json['dayLabel'] as String).trim(),
    title: (json['title'] as String).trim(),
    summary: (json['summary'] as String).trim(),
    dua: (json['dua'] as String).trim(),
  );

  final String id;
  final String dayLabel;
  final String title;
  final String summary;
  final String dua;
}

/// Concise practical fiqh summary (Sujud al-Sahw & Sujud al-Tilawah).
@immutable
final class FiqhRuleCard {
  const FiqhRuleCard({
    required this.id,
    required this.category,
    required this.title,
    required this.points,
    required this.source,
  });

  factory FiqhRuleCard.fromJson(Map<String, dynamic> json) => FiqhRuleCard(
    id: (json['id'] as String).trim(),
    category: (json['category'] as String).trim(),
    title: (json['title'] as String).trim(),
    points: (json['points'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false),
    source: (json['source'] as String).trim(),
  );

  final String id;
  final String category;
  final String title;
  final List<String> points;
  final String source;
}

/// Complete offline Manasik & concise Prayer Fiqh bundle.
@immutable
final class ManasikGuideData {
  const ManasikGuideData({
    required this.title,
    required this.umrahSteps,
    required this.hajjDays,
    required this.fiqhRules,
  });

  factory ManasikGuideData.fromJson(Map<String, dynamic> json) {
    return ManasikGuideData(
      title: (json['title'] as String? ?? 'دليل العمرة والحج وفقه الصلاة')
          .trim(),
      umrahSteps: (json['umrahSteps'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UmrahStep.fromJson)
          .toList(growable: false),
      hajjDays: (json['hajjDays'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(HajjDayCard.fromJson)
          .toList(growable: false),
      fiqhRules: (json['fiqhRules'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FiqhRuleCard.fromJson)
          .toList(growable: false),
    );
  }

  static const String assetPath = 'assets/data/manasik_guide.json';

  final String title;
  final List<UmrahStep> umrahSteps;
  final List<HajjDayCard> hajjDays;
  final List<FiqhRuleCard> fiqhRules;

  static ManasikGuideData? _cache;

  static Future<ManasikGuideData> loadFromAssets() async {
    final existing = _cache;
    if (existing != null) {
      return existing;
    }
    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final parsed = ManasikGuideData.fromJson(decoded);
    _cache = parsed;
    return parsed;
  }
}

/// Type of 7-lap ritual tracked by [TawafSaiCounter].
enum ManasikCounterMode {
  tawaf('الطواف'),
  sai('السعي');

  const ManasikCounterMode(this.labelAr);
  final String labelAr;
}

/// Pure, immutable 7-lap Tawaf & Sa'i counter capped strictly at 7 laps.
@immutable
final class TawafSaiCounter {
  const TawafSaiCounter({
    this.mode = ManasikCounterMode.tawaf,
    this.completedLaps = 0,
  });

  static const int totalLaps = 7;

  final ManasikCounterMode mode;
  final int completedLaps;

  bool get isComplete => completedLaps >= totalLaps;
  int get currentLap => isComplete ? totalLaps : completedLaps + 1;
  double get progress => (completedLaps / totalLaps).clamp(0.0, 1.0);

  TawafSaiCounter increment() {
    if (isComplete) {
      return this;
    }
    return TawafSaiCounter(mode: mode, completedLaps: completedLaps + 1);
  }

  TawafSaiCounter decrement() {
    if (completedLaps <= 0) {
      return this;
    }
    return TawafSaiCounter(mode: mode, completedLaps: completedLaps - 1);
  }

  TawafSaiCounter reset() => TawafSaiCounter(mode: mode);

  TawafSaiCounter switchMode(ManasikCounterMode next) {
    if (next == mode) {
      return this;
    }
    return TawafSaiCounter(mode: next);
  }
}
