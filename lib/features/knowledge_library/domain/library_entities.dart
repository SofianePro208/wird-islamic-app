import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/utils/arabic_normalizer.dart';

/// Structured rich text block inside a Seerah lesson (`assets/data/seerah.json`).
@immutable
final class SeerahBlock {
  const SeerahBlock({required this.type, required this.text, this.label = ''});

  final String type; // p, s, h, b, a, l
  final String text;
  final String label;

  static SeerahBlock? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final text = (raw['x'] as String?)?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    return SeerahBlock(
      type: (raw['t'] as String?)?.trim() ?? 'p',
      text: text,
      label: (raw['k'] as String?)?.trim() ?? '',
    );
  }
}

/// Single lesson inside a chronological Seerah chapter.
@immutable
final class SeerahLesson {
  const SeerahLesson({
    required this.id,
    required this.title,
    required this.blocks,
  });

  final String id;
  final String title;
  final List<SeerahBlock> blocks;

  static SeerahLesson? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final id = (raw['id'] as String?)?.trim() ?? '';
    final title = (raw['title'] as String?)?.trim() ?? '';
    final rawBlocks = raw['blocks'];
    final blocks = <SeerahBlock>[];
    if (rawBlocks is List) {
      for (final b in rawBlocks) {
        final parsed = SeerahBlock.fromJson(b);
        if (parsed != null) {
          blocks.add(parsed);
        }
      }
    }
    if (id.isEmpty || title.isEmpty || blocks.isEmpty) {
      return null;
    }
    return SeerahLesson(
      id: id,
      title: title,
      blocks: List.unmodifiable(blocks),
    );
  }
}

/// Chronological Seerah chapter belonging to a historical part.
@immutable
final class SeerahChapter {
  const SeerahChapter({
    required this.id,
    required this.partTitle,
    required this.title,
    required this.period,
    required this.lessons,
  });

  final String id;
  final String partTitle;
  final String title;
  final String period;
  final List<SeerahLesson> lessons;

  String get favKey => 'seerah:$id';

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    final hay = ArabicNormalizer.normalizeForSearch(
      '$title $partTitle $period ${lessons.map((l) => l.title).join(' ')}',
    );
    return hay.contains(normalizedQuery);
  }
}

/// Historical period part grouping chronological Seerah chapters.
@immutable
final class SeerahPart {
  const SeerahPart({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.period,
    required this.chapters,
  });

  final String id;
  final String title;
  final String subtitle;
  final String period;
  final List<SeerahChapter> chapters;
}

/// Chapter inside a prophet's story (`assets/data/prophet_stories.json`).
@immutable
final class ProphetChapter {
  const ProphetChapter({
    required this.titleAr,
    required this.contentAr,
    required this.lessonsAr,
    required this.quranReferences,
  });

  final String titleAr;
  final String contentAr;
  final List<String> lessonsAr;
  final List<String> quranReferences;

  static ProphetChapter? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final title = (raw['titleAr'] as String?)?.trim() ?? '';
    final content = (raw['contentAr'] as String?)?.trim() ?? '';
    if (title.isEmpty || content.isEmpty) {
      return null;
    }
    final lessons = <String>[];
    final rawLessons = raw['lessonsAr'];
    if (rawLessons is List) {
      for (final item in rawLessons) {
        if (item is String && item.trim().isNotEmpty) {
          lessons.add(item.trim());
        }
      }
    }
    final refs = <String>[];
    final rawRefs = raw['quranReferences'];
    if (rawRefs is List) {
      for (final item in rawRefs) {
        if (item is String && item.trim().isNotEmpty) {
          refs.add(item.trim());
        }
      }
    }
    return ProphetChapter(
      titleAr: title,
      contentAr: content,
      lessonsAr: List.unmodifiable(lessons),
      quranReferences: List.unmodifiable(refs),
    );
  }
}

/// Complete story of a prophet in Modern Standard Arabic with extracted morals.
@immutable
final class ProphetStory {
  const ProphetStory({
    required this.id,
    required this.order,
    required this.nameAr,
    required this.summaryAr,
    required this.chapters,
  });

  final String id;
  final int order;
  final String nameAr;
  final String summaryAr;
  final List<ProphetChapter> chapters;

  String get favKey => 'prophet:$id';

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    final hay = ArabicNormalizer.normalizeForSearch(
      '$nameAr $summaryAr ${chapters.map((c) => c.titleAr).join(' ')}',
    );
    return hay.contains(normalizedQuery);
  }
}

/// Block element inside a Fiqh / Salah Q&A topic.
@immutable
final class FiqhBlock {
  const FiqhBlock({
    required this.type,
    required this.text,
    this.reference = '',
  });

  final String type; // heading, text, verse, hadith, list
  final String text;
  final String reference;

  static FiqhBlock? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final text = (raw['text'] as String?)?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    return FiqhBlock(
      type: (raw['type'] as String?)?.trim() ?? 'text',
      text: text,
      reference: (raw['reference'] as String?)?.trim() ?? '',
    );
  }
}

/// Single practical Fiqh Q&A card.
@immutable
final class FiqhTopic {
  const FiqhTopic({
    required this.id,
    required this.categoryId,
    required this.categoryTitle,
    required this.question,
    required this.intro,
    required this.blocks,
  });

  final String id;
  final String categoryId;
  final String categoryTitle;
  final String question;
  final String intro;
  final List<FiqhBlock> blocks;

  String get favKey => 'fiqh:$categoryId:$id';

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return true;
    }
    final hay = ArabicNormalizer.normalizeForSearch(
      '$question $categoryTitle $intro',
    );
    return hay.contains(normalizedQuery);
  }
}

/// Categorized collection of Fiqh / Salah Q&A cards.
@immutable
final class FiqhCategory {
  const FiqhCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.topics,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<FiqhTopic> topics;
}

/// Immutable bundle containing all offline Phase 18 Knowledge Library datasets.
@immutable
final class KnowledgeLibraryData {
  const KnowledgeLibraryData({
    required this.seerahParts,
    required this.prophets,
    required this.fiqhCategories,
  });

  final List<SeerahPart> seerahParts;
  final List<ProphetStory> prophets;
  final List<FiqhCategory> fiqhCategories;

  List<SeerahChapter> get allSeerahChapters =>
      seerahParts.expand((p) => p.chapters).toList(growable: false);

  List<FiqhTopic> get allFiqhTopics =>
      fiqhCategories.expand((c) => c.topics).toList(growable: false);

  static List<SeerahPart> parseSeerah(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      return const <SeerahPart>[];
    }
    final rawParts = decoded['parts'];
    if (rawParts is! List) {
      return const <SeerahPart>[];
    }
    final parts = <SeerahPart>[];
    for (final p in rawParts) {
      if (p is! Map<String, dynamic>) {
        continue;
      }
      final partTitle = (p['title'] as String?)?.trim() ?? '';
      final rawChapters = p['chapters'];
      final chapters = <SeerahChapter>[];
      if (rawChapters is List) {
        for (final c in rawChapters) {
          if (c is! Map<String, dynamic>) {
            continue;
          }
          final cid = (c['id'] as String?)?.trim() ?? '';
          final cTitle = (c['title'] as String?)?.trim() ?? '';
          final rawLessons = c['lessons'];
          final lessons = <SeerahLesson>[];
          if (rawLessons is List) {
            for (final ls in rawLessons) {
              final parsedLesson = SeerahLesson.fromJson(ls);
              if (parsedLesson != null) {
                lessons.add(parsedLesson);
              }
            }
          }
          if (cid.isNotEmpty && cTitle.isNotEmpty && lessons.isNotEmpty) {
            chapters.add(
              SeerahChapter(
                id: cid,
                partTitle: partTitle,
                title: cTitle,
                period: (c['period'] as String?)?.trim() ?? '',
                lessons: List.unmodifiable(lessons),
              ),
            );
          }
        }
      }
      if (partTitle.isNotEmpty && chapters.isNotEmpty) {
        parts.add(
          SeerahPart(
            id: (p['id'] as String?)?.trim() ?? partTitle,
            title: partTitle,
            subtitle: (p['subtitle'] as String?)?.trim() ?? '',
            period: (p['period'] as String?)?.trim() ?? '',
            chapters: List.unmodifiable(chapters),
          ),
        );
      }
    }
    return List.unmodifiable(parts);
  }

  static List<ProphetStory> parseProphetStories(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      return const <ProphetStory>[];
    }
    final rawProphets = decoded['prophets'];
    if (rawProphets is! List) {
      return const <ProphetStory>[];
    }
    final list = <ProphetStory>[];
    for (final item in rawProphets) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final id = (item['id'] as String?)?.trim() ?? '';
      final nameAr = (item['nameAr'] as String?)?.trim() ?? '';
      final summaryAr = (item['summaryAr'] as String?)?.trim() ?? '';
      final rawChapters = item['chapters'] ?? item['adult'];
      final chapters = <ProphetChapter>[];
      if (rawChapters is List) {
        for (final ch in rawChapters) {
          final parsed = ProphetChapter.fromJson(ch);
          if (parsed != null) {
            chapters.add(parsed);
          }
        }
      }
      if (id.isNotEmpty &&
          nameAr.isNotEmpty &&
          summaryAr.isNotEmpty &&
          chapters.isNotEmpty) {
        final rawOrder = item['order'];
        final order = rawOrder is num
            ? rawOrder.toInt()
            : int.tryParse(rawOrder?.toString() ?? '') ?? (list.length + 1);
        list.add(
          ProphetStory(
            id: id,
            order: order,
            nameAr: nameAr,
            summaryAr: summaryAr,
            chapters: List.unmodifiable(chapters),
          ),
        );
      }
    }
    list.sort((a, b) => a.order.compareTo(b.order));
    return List.unmodifiable(list);
  }

  static List<FiqhCategory> parseFiqhCategories(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      return const <FiqhCategory>[];
    }
    final rawCats = decoded['categories'];
    if (rawCats is! List) {
      return const <FiqhCategory>[];
    }
    final categories = <FiqhCategory>[];
    for (final cat in rawCats) {
      if (cat is! Map<String, dynamic>) {
        continue;
      }
      final catId = (cat['id'] as String?)?.trim() ?? '';
      final catTitle = (cat['title'] as String?)?.trim() ?? '';
      final rawTopics = cat['topics'];
      final topics = <FiqhTopic>[];
      if (rawTopics is List) {
        for (final t in rawTopics) {
          if (t is! Map<String, dynamic>) {
            continue;
          }
          final tid = (t['id'] as String?)?.trim() ?? '';
          final q = (t['question'] as String?)?.trim() ?? '';
          final intro = (t['intro'] as String?)?.trim() ?? '';
          final rawBlocks = t['blocks'];
          final blocks = <FiqhBlock>[];
          if (rawBlocks is List) {
            for (final b in rawBlocks) {
              final parsed = FiqhBlock.fromJson(b);
              if (parsed != null) {
                blocks.add(parsed);
              }
            }
          }
          if (tid.isNotEmpty &&
              q.isNotEmpty &&
              (intro.isNotEmpty || blocks.isNotEmpty)) {
            topics.add(
              FiqhTopic(
                id: tid,
                categoryId: catId,
                categoryTitle: catTitle,
                question: q,
                intro: intro,
                blocks: List.unmodifiable(blocks),
              ),
            );
          }
        }
      }
      if (catId.isNotEmpty && catTitle.isNotEmpty && topics.isNotEmpty) {
        categories.add(
          FiqhCategory(
            id: catId,
            title: catTitle,
            subtitle: (cat['subtitle'] as String?)?.trim() ?? '',
            topics: List.unmodifiable(topics),
          ),
        );
      }
    }
    return List.unmodifiable(categories);
  }

  /// Combines `salah_guide.json` and `fiqh.json` with core acts of worship
  /// ordered first: Purification, Prayer, Fasting, and Zakah.
  static List<FiqhCategory> mergeWorshipFiqh({
    required String salahGuideJson,
    required String fiqhJson,
  }) {
    final all = <FiqhCategory>[
      ...parseFiqhCategories(salahGuideJson),
      ...parseFiqhCategories(fiqhJson),
    ];
    const priorityOrder = <String>[
      'tahara',
      'how-to-pray',
      'siyam',
      'zakah',
      'sunan-nawafil',
      'travel-prayer',
      'special-prayers',
      'istikhara',
      'eclipse-rain',
      'hajj',
      'islam-pillars',
      'aqeedah',
      'adab',
    ];
    int rank(FiqhCategory c) {
      final idx = priorityOrder.indexOf(c.id);
      return idx == -1 ? priorityOrder.length : idx;
    }

    final sorted = List<FiqhCategory>.of(all)
      ..sort((a, b) => rank(a).compareTo(rank(b)));
    return List.unmodifiable(sorted);
  }
}
