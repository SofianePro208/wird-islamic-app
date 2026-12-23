import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wird/core/database/app_database.dart';
import 'package:wird/features/adhkar/data/drift_adhkar_repository.dart';

void main() {
  late AppDatabase db;
  late DriftAdhkarRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftAdhkarRepository(
      db,
      assetLoader: () => File('assets/data/adhkar_hisn.json').readAsString(),
    );
  });

  tearDown(() => db.close());

  test('seeds all 10 verified Hisn al-Muslim & Quranic categories with zero missing references', () async {
    final res = await repo.ensureSeeded();
    expect(res.isSuccess, isTrue);
    expect(res.valueOrNull, 157);

    final summary = await repo.watchDailySummary('2026-12-23').first;
    expect(summary.categories, hasLength(10));
    expect(summary.totalItems, 157);

    final titles = summary.categories.map((c) => c.titleAr).toList();
    expect(
      titles,
      containsAll([
        'أذكار الصباح',
        'أذكار المساء',
        'أذكار بعد الصلاة',
        'أذكار النوم',
        'أذكار الاستيقاظ',
        'أدعية قرآنية',
        'أدعية نبوية جامعة',
        'أذكار المسجد',
        'أذكار المنزل والوضوء',
        'أذكار السفر',
      ]),
    );

    for (final cat in summary.categories) {
      final items = await repo.watchItemsInCategory(cat.id, '2026-12-23').first;
      expect(
        items,
        isNotEmpty,
        reason: 'Category ${cat.titleAr} must not be empty',
      );
      for (final item in items) {
        expect(item.contentAr.trim(), isNotEmpty);
        expect(item.referenceAr.trim(), isNotEmpty);
        expect(item.targetCount, greaterThanOrEqualTo(1));
      }
    }
  });

  test('tracks daily progress, favorites, rollover, search, and idempotent re-seeding', () async {
    await repo.ensureSeeded();

    final morning = await repo.watchItemsInCategory(1, '2026-12-23').first;
    final ayatulKursi = morning.first;
    expect(ayatulKursi.targetCount, 1);

    final completed = await repo.incrementItem(ayatulKursi.id, '2026-12-23');
    expect(completed.valueOrNull, isTrue);

    final favToggle = await repo.toggleFavorite(ayatulKursi.id);
    expect(favToggle.valueOrNull, isTrue);

    // Re-seeding must not overwrite user counts or favorites.
    await repo.ensureSeeded();
    final sameDay = await repo.watchItemsInCategory(1, '2026-12-23').first;
    expect(sameDay.first.isCompleted, isTrue);
    expect(sameDay.first.isFavorite, isTrue);

    // Next calendar day rolls daily progress back to 0 while keeping favorites.
    final nextDay = await repo.watchItemsInCategory(1, '2026-12-24').first;
    expect(nextDay.first.currentCount, 0);
    expect(nextDay.first.isFavorite, isTrue);

    // Arabic normalized search finds items without diacritics.
    final search = await repo.searchItems('الكرسي', '2026-12-23');
    expect(search.valueOrNull, isNotEmpty);

    await repo.resetCategory(1, '2026-12-23');
    final resetCheck = await repo.watchItemsInCategory(1, '2026-12-23').first;
    expect(resetCheck.every((it) => it.currentCount == 0), isTrue);
  });
}
