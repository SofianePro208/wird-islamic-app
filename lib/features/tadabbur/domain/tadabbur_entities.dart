import 'package:flutter/foundation.dart';

import '../../../core/utils/arabic_normalizer.dart';
import '../../quran/domain/quran_entities.dart';

/// Personal reflection / Tadabbur note linked to a specific ayah and narration.
@immutable
final class TadabburNote {
  const TadabburNote({
    required this.id,
    required this.riwayah,
    required this.surahId,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.pageNumber,
    required this.content,
    required this.tags,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TadabburNote.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'] as String?;
    final updatedRaw = json['updatedAt'] as String?;
    final rawTags = json['tags'];
    final tags = rawTags is List
        ? rawTags
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    final created =
        (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
        DateTime.now();
    return TadabburNote(
      id: (json['id'] as String?) ?? '${created.microsecondsSinceEpoch}',
      riwayah: QuranRiwayah.fromKey(json['riwayah'] as String?),
      surahId: ((json['surahId'] as num?)?.toInt() ?? 1).clamp(1, 114),
      surahNameAr: (json['surahNameAr'] as String?) ?? '',
      ayahNumber: ((json['ayahNumber'] as num?)?.toInt() ?? 1).clamp(1, 300),
      pageNumber: ((json['pageNumber'] as num?)?.toInt() ?? 1).clamp(1, 604),
      content: (json['content'] as String?) ?? '',
      tags: tags,
      createdAt: created,
      updatedAt:
          (updatedRaw != null ? DateTime.tryParse(updatedRaw) : null) ??
          created,
    );
  }

  static const List<String> presetTags = <String>[
    'تدبر',
    'هداية',
    'دعاء',
    'عمل',
    'حفظ',
    'فائدة',
  ];

  final String id;
  final QuranRiwayah riwayah;
  final int surahId;
  final String surahNameAr;
  final int ayahNumber;
  final int pageNumber;
  final String content;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get ayahKey => '${riwayah.name}:$surahId:$ayahNumber';

  TadabburNote copyWith({
    String? content,
    List<String>? tags,
    DateTime? updatedAt,
  }) {
    return TadabburNote(
      id: id,
      riwayah: riwayah,
      surahId: surahId,
      surahNameAr: surahNameAr,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber,
      content: content ?? this.content,
      tags: tags ?? this.tags,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'riwayah': riwayah.name,
    'surahId': surahId,
    'surahNameAr': surahNameAr,
    'ayahNumber': ayahNumber,
    'pageNumber': pageNumber,
    'content': content,
    'tags': tags,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  /// Filters notes using normalized Arabic matching (diacritic-insensitive).
  static List<TadabburNote> filter(
    Iterable<TadabburNote> notes, {
    String query = '',
    String? tag,
  }) {
    final normQuery = ArabicNormalizer.normalizeForSearch(query);
    final result = notes
        .where((note) {
          if (tag != null && tag.isNotEmpty && !note.tags.contains(tag)) {
            return false;
          }
          if (normQuery.isEmpty) {
            return true;
          }
          final contentMatch = ArabicNormalizer.normalizeForSearch(note.content)
              .contains(normQuery);
          final surahMatch = ArabicNormalizer.normalizeForSearch(
            note.surahNameAr,
          ).contains(normQuery);
          final tagMatch = note.tags.any(
            (t) => ArabicNormalizer.normalizeForSearch(t).contains(normQuery),
          );
          final numMatch = note.ayahNumber.toString() == normQuery;
          return contentMatch || surahMatch || tagMatch || numMatch;
        })
        .toList(growable: false);
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  /// Renders all notes cleanly as shareable plain Arabic text.
  static String exportAsPlainText(List<TadabburNote> notes) {
    if (notes.isEmpty) {
      return '';
    }
    final buf = StringBuffer('دفتر التدبر — تطبيق وِرد\n');
    buf.writeln('عدد الملاحظات: ${notes.length}');
    buf.writeln('────────────────────');
    for (final note in notes) {
      buf.writeln(
        '• سورة ${note.surahNameAr} — آية ${note.ayahNumber} (صفحة ${note.pageNumber}) [${note.riwayah == QuranRiwayah.warsh ? 'ورش' : 'حفص'}]',
      );
      if (note.tags.isNotEmpty) {
        buf.writeln('  الوسوم: ${note.tags.join('، ')}');
      }
      buf.writeln('  ${note.content.trim()}');
      buf.writeln();
    }
    return buf.toString().trim();
  }
}
