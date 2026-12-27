import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/database/app_database.dart' hide AdhkarCategory;
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../domain/adhkar_entities.dart';
import '../domain/adhkar_repository.dart';

Map<String, dynamic> _decodeAdhkarSeedMap(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

/// Drift-backed offline implementation seeding verified Hisn al-Muslim data
/// from `assets/data/adhkar_hisn.json`.
class DriftAdhkarRepository implements AdhkarRepository {
  DriftAdhkarRepository(this._db, {Future<String> Function()? assetLoader})
    : _assetLoader =
          assetLoader ??
          (() => rootBundle.loadString('assets/data/adhkar_hisn.json'));

  final AppDatabase _db;
  final Future<String> Function() _assetLoader;
  Future<Result<int>>? _inFlightSeed;

  @override
  Future<Result<int>> ensureSeeded() {
    return _inFlightSeed ??= _performSeed().whenComplete(() {
      _inFlightSeed = null;
    });
  }

  Future<Result<int>> _performSeed() async {
    try {
      final raw = await _assetLoader();
      final decoded = await compute(_decodeAdhkarSeedMap, raw);
      final rawCategories = decoded['categories'] as List<dynamic>;

      var expectedItems = 0;
      for (final rawCat in rawCategories) {
        expectedItems +=
            ((rawCat as Map<String, dynamic>)['items'] as List<dynamic>).length;
      }

      final existingCats = await (_db.select(_db.adhkarCategories)).get();
      final existingItems = await (_db.select(_db.adhkarItems)).get();
      if (existingCats.length == rawCategories.length &&
          existingItems.length == expectedItems) {
        return Success(expectedItems);
      }

      final catCompanions = <AdhkarCategoriesCompanion>[];
      final itemCompanions = <AdhkarItemsCompanion>[];

      for (final rawCat in rawCategories) {
        final cat = rawCat as Map<String, dynamic>;
        final catId = cat['id'] as int;
        catCompanions.add(
          AdhkarCategoriesCompanion.insert(
            id: Value(catId),
            titleAr: cat['titleAr'] as String,
            iconKey: cat['iconKey'] as String,
            sortOrder: cat['sortOrder'] as int,
          ),
        );

        final rawItems = cat['items'] as List<dynamic>;
        for (var i = 0; i < rawItems.length; i++) {
          final item = rawItems[i] as Map<String, dynamic>;
          final count = (item['count'] as int).clamp(1, 1000);
          itemCompanions.add(
            AdhkarItemsCompanion.insert(
              id: Value(item['id'] as int),
              categoryId: catId,
              contentAr: item['text'] as String,
              referenceAr: Value((item['reference'] as String?) ?? ''),
              virtueAr: Value((item['virtue'] as String?) ?? ''),
              targetCount: Value(count),
              sortOrder: i + 1,
            ),
          );
        }
      }

      await _db.transaction(() async {
        await _db.batch((batch) {
          batch.insertAll(
            _db.adhkarCategories,
            catCompanions,
            mode: InsertMode.insertOrIgnore,
          );
          batch.insertAll(
            _db.adhkarItems,
            itemCompanions,
            mode: InsertMode.insertOrIgnore,
          );
        });
      });

      return Success(itemCompanions.length);
    } catch (error) {
      return Err(
        StorageFailure(
          message: 'تعذّر تجهيز قاعدة بيانات الأذكار المحلية.',
          cause: error,
        ),
      );
    }
  }

  @override
  Stream<AdhkarDailySummary> watchDailySummary(String todayKey) {
    final query = _db.select(_db.adhkarCategories)
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);

    return query.watch().asyncMap((cats) async {
      final items = await _db.select(_db.adhkarItems).get();
      final totalByCat = <int, int>{};
      final doneByCat = <int, int>{};
      var favCount = 0;

      for (final item in items) {
        totalByCat[item.categoryId] = (totalByCat[item.categoryId] ?? 0) + 1;
        final effectiveCount = item.lastUpdatedDate == todayKey
            ? item.currentCount
            : 0;
        if (effectiveCount >= item.targetCount) {
          doneByCat[item.categoryId] = (doneByCat[item.categoryId] ?? 0) + 1;
        }
        if (item.isFavorite) {
          favCount++;
        }
      }

      return AdhkarDailySummary(
        categories: cats
            .map(
              (c) => AdhkarCategory(
                id: c.id,
                titleAr: c.titleAr,
                iconKey: c.iconKey,
                sortOrder: c.sortOrder,
                totalItems: totalByCat[c.id] ?? 0,
                completedItems: doneByCat[c.id] ?? 0,
              ),
            )
            .toList(growable: false),
        favoritesCount: favCount,
      );
    }).distinct();
  }

  @override
  Stream<List<AdhkarItemModel>> watchItemsInCategory(
    int categoryId,
    String todayKey,
  ) {
    final query =
        _db.select(_db.adhkarItems).join([
            innerJoin(
              _db.adhkarCategories,
              _db.adhkarCategories.id.equalsExp(_db.adhkarItems.categoryId),
            ),
          ])
          ..where(_db.adhkarItems.categoryId.equals(categoryId))
          ..orderBy([OrderingTerm.asc(_db.adhkarItems.sortOrder)]);

    return query.watch().map(
      (rows) => rows.map((row) => _mapJoinedRow(row, todayKey)).toList(),
    );
  }

  @override
  Stream<List<AdhkarItemModel>> watchFavorites(String todayKey) {
    final query =
        _db.select(_db.adhkarItems).join([
            innerJoin(
              _db.adhkarCategories,
              _db.adhkarCategories.id.equalsExp(_db.adhkarItems.categoryId),
            ),
          ])
          ..where(_db.adhkarItems.isFavorite.equals(true))
          ..orderBy([
            OrderingTerm.asc(_db.adhkarItems.categoryId),
            OrderingTerm.asc(_db.adhkarItems.sortOrder),
          ]);

    return query.watch().map(
      (rows) => rows.map((row) => _mapJoinedRow(row, todayKey)).toList(),
    );
  }

  @override
  Future<Result<List<AdhkarItemModel>>> searchItems(
    String query,
    String todayKey,
  ) async {
    try {
      final normalizedQuery = ArabicNormalizer.normalizeForSearch(query);
      if (normalizedQuery.isEmpty) {
        return const Success([]);
      }
      final joined =
          await (_db.select(_db.adhkarItems).join([
                innerJoin(
                  _db.adhkarCategories,
                  _db.adhkarCategories.id.equalsExp(_db.adhkarItems.categoryId),
                ),
              ])..orderBy([
                OrderingTerm.asc(_db.adhkarItems.categoryId),
                OrderingTerm.asc(_db.adhkarItems.sortOrder),
              ]))
              .get();

      final matches = <AdhkarItemModel>[];
      for (final row in joined) {
        final model = _mapJoinedRow(row, todayKey);
        final haystack = ArabicNormalizer.normalizeForSearch(
          '${model.contentAr} ${model.virtueAr} ${model.referenceAr} ${model.categoryTitleAr}',
        );
        if (haystack.contains(normalizedQuery)) {
          matches.add(model);
        }
      }
      return Success(matches);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر البحث في الأذكار حالياً.', cause: error),
      );
    }
  }

  @override
  Future<Result<bool>> incrementItem(int itemId, String todayKey) async {
    try {
      final row = await (_db.select(
        _db.adhkarItems,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (row == null) {
        return const Err(ValidationFailure(message: 'تعذّر العثور على الذكر.'));
      }
      final effective = row.lastUpdatedDate == todayKey ? row.currentCount : 0;
      if (effective >= row.targetCount) {
        return const Success(true);
      }
      final next = effective + 1;
      await (_db.update(
        _db.adhkarItems,
      )..where((t) => t.id.equals(itemId))).write(
        AdhkarItemsCompanion(
          currentCount: Value(next),
          lastUpdatedDate: Value(todayKey),
        ),
      );
      return Success(next >= row.targetCount);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر حفظ عداد الذكر محلياً.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> resetItem(int itemId, String todayKey) async {
    try {
      await (_db.update(
        _db.adhkarItems,
      )..where((t) => t.id.equals(itemId))).write(
        AdhkarItemsCompanion(
          currentCount: const Value(0),
          lastUpdatedDate: Value(todayKey),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر إعادة تعيين عداد الذكر.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> resetCategory(int categoryId, String todayKey) async {
    try {
      await (_db.update(
        _db.adhkarItems,
      )..where((t) => t.categoryId.equals(categoryId))).write(
        AdhkarItemsCompanion(
          currentCount: const Value(0),
          lastUpdatedDate: Value(todayKey),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(
          message: 'تعذّر إعادة تعيين القسم حالياً.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<bool>> toggleFavorite(int itemId) async {
    try {
      final row = await (_db.select(
        _db.adhkarItems,
      )..where((t) => t.id.equals(itemId))).getSingleOrNull();
      if (row == null) {
        return const Err(ValidationFailure(message: 'تعذّر العثور على الذكر.'));
      }
      final next = !row.isFavorite;
      await (_db.update(_db.adhkarItems)..where((t) => t.id.equals(itemId)))
          .write(AdhkarItemsCompanion(isFavorite: Value(next)));
      return Success(next);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر تحديث المفضلة محلياً.', cause: error),
      );
    }
  }

  AdhkarItemModel _mapJoinedRow(TypedResult row, String todayKey) {
    final item = row.readTable(_db.adhkarItems);
    final cat = row.readTable(_db.adhkarCategories);
    final effectiveCount = item.lastUpdatedDate == todayKey
        ? item.currentCount
        : 0;
    return AdhkarItemModel(
      id: item.id,
      categoryId: item.categoryId,
      categoryTitleAr: cat.titleAr,
      contentAr: item.contentAr,
      referenceAr: item.referenceAr,
      virtueAr: item.virtueAr,
      targetCount: item.targetCount,
      currentCount: effectiveCount.clamp(0, item.targetCount),
      isFavorite: item.isFavorite,
      sortOrder: item.sortOrder,
    );
  }
}
