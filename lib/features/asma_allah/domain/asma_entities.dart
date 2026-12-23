import 'package:flutter/foundation.dart';

/// Single Name of Allah entry loaded from `assets/data/asma_allah.json`.
@immutable
final class AllahName {
  const AllahName({
    required this.id,
    required this.name,
    required this.nameArabic,
    required this.meaning,
    required this.reflection,
    this.evidenceText = '',
    this.evidenceSource = '',
    this.relatedNames = const <String>[],
  });

  factory AllahName.fromJson(Map<String, dynamic> json) {
    final rawRelated = json['relatedNames'];
    return AllahName(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String).trim(),
      nameArabic: (json['nameArabic'] as String).trim(),
      meaning: (json['meaning'] as String).trim(),
      reflection: (json['reflection'] as String).trim(),
      evidenceText: (json['evidenceText'] as String? ?? '').trim(),
      evidenceSource: (json['evidenceSource'] as String? ?? '').trim(),
      relatedNames: rawRelated is List
          ? rawRelated
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList(growable: false)
          : const <String>[],
    );
  }

  final int id;
  final String name;
  final String nameArabic;
  final String meaning;
  final String reflection;
  final String evidenceText;
  final String evidenceSource;
  final List<String> relatedNames;

  bool get hasQuranEvidence => evidenceText.isNotEmpty;

  String toShareText() {
    final buffer = StringBuffer()
      ..writeln('$nameArabic — من أسماء الله الحسنى ($id)')
      ..writeln()
      ..writeln('المعنى: $meaning')
      ..writeln()
      ..writeln(reflection);
    if (hasQuranEvidence) {
      buffer
        ..writeln()
        ..writeln('الدليل: $evidenceText')
        ..writeln(evidenceSource.isNotEmpty ? '($evidenceSource)' : '');
    }
    buffer
      ..writeln()
      ..write('— تطبيق وِرد');
    return buffer.toString();
  }
}

/// Filter modes for browsing the 99 Names of Allah.
enum AsmaFilterMode {
  all('الكل'),
  favorites('المفضلة'),
  withEvidence('مقترن بآية');

  const AsmaFilterMode(this.labelAr);
  final String labelAr;
}
