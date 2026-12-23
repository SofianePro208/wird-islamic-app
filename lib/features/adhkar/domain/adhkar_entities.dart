import 'package:flutter/foundation.dart';

/// Offline category from Hisn al-Muslim or bundled Quranic supplications.
@immutable
final class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.titleAr,
    required this.iconKey,
    required this.sortOrder,
    this.totalItems = 0,
    this.completedItems = 0,
  });

  final int id;
  final String titleAr;
  final String iconKey;
  final int sortOrder;
  final int totalItems;
  final int completedItems;

  double get progress => totalItems == 0 ? 0.0 : completedItems / totalItems;
  bool get isCompleted => totalItems > 0 && completedItems >= totalItems;
}

/// Individual dhikr entry with repeat target, virtue, source reference,
/// daily completion count, and favorite state.
@immutable
final class AdhkarItemModel {
  const AdhkarItemModel({
    required this.id,
    required this.categoryId,
    required this.categoryTitleAr,
    required this.contentAr,
    required this.referenceAr,
    required this.virtueAr,
    required this.targetCount,
    required this.currentCount,
    required this.isFavorite,
    required this.sortOrder,
  });

  final int id;
  final int categoryId;
  final String categoryTitleAr;
  final String contentAr;
  final String referenceAr;
  final String virtueAr;
  final int targetCount;
  final int currentCount;
  final bool isFavorite;
  final int sortOrder;

  int get remainingCount => (targetCount - currentCount).clamp(0, targetCount);

  bool get isCompleted => currentCount >= targetCount;

  /// Quranic duas category uses the bundled Uthmani font for proper glyphs.
  bool get isQuranicText => categoryId == 6;

  String get shareText {
    final buffer = StringBuffer(contentAr);
    if (virtueAr.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln()
        ..write('الفضل: $virtueAr');
    }
    if (referenceAr.isNotEmpty) {
      buffer
        ..writeln()
        ..write('المصدر: $referenceAr');
    }
    buffer
      ..writeln()
      ..write('— تطبيق وِرد');
    return buffer.toString();
  }
}

/// Daily aggregate across all Adhkar categories.
@immutable
final class AdhkarDailySummary {
  const AdhkarDailySummary({
    required this.categories,
    required this.favoritesCount,
  });

  final List<AdhkarCategory> categories;
  final int favoritesCount;

  int get totalItems => categories.fold(0, (sum, c) => sum + c.totalItems);
  int get completedItems =>
      categories.fold(0, (sum, c) => sum + c.completedItems);
  double get progress => totalItems == 0 ? 0.0 : completedItems / totalItems;
}
