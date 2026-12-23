import 'package:flutter/foundation.dart';

/// Single authentic hadith entry from Imam al-Nawawi's 42-hadith collection.
@immutable
final class NawawiHadith {
  const NawawiHadith({
    required this.id,
    required this.title,
    required this.text,
    required this.narrator,
    required this.source,
    required this.explanation,
    required this.benefits,
  });

  factory NawawiHadith.fromJson(Map<String, dynamic> json) {
    final rawBenefits = json['benefits'];
    return NawawiHadith(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String).trim(),
      text: (json['text'] as String).trim(),
      narrator: (json['narrator'] as String).trim(),
      source: (json['source'] as String).trim(),
      explanation: (json['explanation'] as String).trim(),
      benefits: rawBenefits is List
          ? rawBenefits
                .map((item) => item.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList(growable: false)
          : const <String>[],
    );
  }

  final int id;
  final String title;
  final String text;
  final String narrator;
  final String source;
  final String explanation;
  final List<String> benefits;

  String toShareText() {
    final buffer = StringBuffer()
      ..writeln('الحديث $id من الأربعين النووية: $title')
      ..writeln()
      ..writeln(text)
      ..writeln()
      ..writeln('الراوي: $narrator • التخريج: $source');
    if (benefits.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('أبرز الفوائد:');
      for (final benefit in benefits) {
        buffer.writeln('• $benefit');
      }
    }
    buffer
      ..writeln()
      ..write('— تطبيق وِرد');
    return buffer.toString();
  }
}

/// Deterministic offline selector for the Home screen's "حديث اليوم" card.
abstract final class DailyHadithSelector {
  /// Returns the zero-based index for [date] within [count] items.
  ///
  /// Uses UTC calendar-day epochs so timezone offsets or DST shifts never
  /// cause a mid-day flicker, rotating smoothly through all 42 hadiths.
  static int indexForDate(DateTime date, int count) {
    if (count <= 0) {
      return 0;
    }
    final utcDay = DateTime.utc(date.year, date.month, date.day);
    final daysSinceEpoch = utcDay.millisecondsSinceEpoch ~/ 86400000;
    final mod = daysSinceEpoch % count;
    return mod < 0 ? mod + count : mod;
  }

  /// Selects the deterministic hadith of the day for [date].
  static NawawiHadith? selectForDate(
    List<NawawiHadith> hadiths,
    DateTime date,
  ) {
    if (hadiths.isEmpty) {
      return null;
    }
    return hadiths[indexForDate(date, hadiths.length)];
  }
}
