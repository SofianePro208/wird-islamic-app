import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/failures.dart';
import '../../../core/errors/result.dart';
import '../domain/tasbih_entities.dart';
import '../domain/tasbih_repository.dart';

/// Drift-backed Tasbih repository persisting every single tap immediately so
/// counts survive app restarts or force closes.
class DriftTasbihRepository implements TasbihRepository {
  DriftTasbihRepository(this._db);

  final AppDatabase _db;
  Future<Result<void>>? _inFlightSeed;

  @override
  Future<Result<void>> ensurePresets() {
    return _inFlightSeed ??= _performSeed().whenComplete(() {
      _inFlightSeed = null;
    });
  }

  Future<Result<void>> _performSeed() async {
    try {
      final existingCount = await (_db.select(_db.tasbihCounters)).get();
      if (existingCount.isNotEmpty) {
        return const Success(null);
      }
      await _db.batch((batch) {
        for (var i = 0; i < TasbihCounterModel.defaultPresets.length; i++) {
          final preset = TasbihCounterModel.defaultPresets[i];
          batch.insert(
            _db.tasbihCounters,
            TasbihCountersCompanion.insert(
              titleAr: preset.titleAr,
              target: Value(preset.target),
              isPreset: const Value(true),
              sortOrder: Value(i + 1),
            ),
          );
        }
      });
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(
          message: 'تعذّر تهيئة أذكار المسبحة المحلية.',
          cause: error,
        ),
      );
    }
  }

  @override
  Stream<List<TasbihCounterModel>> watchAll(String todayKey) {
    final query = _db.select(_db.tasbihCounters)
      ..orderBy([
        (t) => OrderingTerm.desc(t.isPreset),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return query.watch().map(
      (rows) => rows.map((r) => _mapRow(r, todayKey)).toList(growable: false),
    );
  }

  @override
  Future<Result<TasbihTapResult>> increment(int id, String todayKey) async {
    try {
      return await _db.transaction(() async {
        final row = await (_db.select(
          _db.tasbihCounters,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (row == null) {
          return const Err<TasbihTapResult>(
            ValidationFailure(message: 'تعذّر العثور على الذكر المحدد.'),
          );
        }

        final isSameDay = row.lastUpdatedDate == todayKey;
        final nextToday = (isSameDay ? row.todayCount : 0) + 1;
        final nextTotal = row.totalCount + 1;

        var nextCurrent = row.currentCount + 1;
        var nextLaps = row.laps;
        var reachedTarget = false;

        if (row.target > 0 && nextCurrent >= row.target) {
          reachedTarget = true;
          nextCurrent = 0;
          nextLaps = row.laps + 1;
        }

        await (_db.update(
          _db.tasbihCounters,
        )..where((t) => t.id.equals(id))).write(
          TasbihCountersCompanion(
            currentCount: Value(nextCurrent),
            laps: Value(nextLaps),
            todayCount: Value(nextToday),
            totalCount: Value(nextTotal),
            lastUpdatedDate: Value(todayKey),
          ),
        );

        return Success(
          TasbihTapResult(
            counter: TasbihCounterModel(
              id: row.id,
              titleAr: row.titleAr,
              target: row.target,
              currentCount: nextCurrent,
              laps: nextLaps,
              todayCount: nextToday,
              totalCount: nextTotal,
              isPreset: row.isPreset,
              sortOrder: row.sortOrder,
            ),
            reachedTarget: reachedTarget,
          ),
        );
      });
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر حفظ عدد التسبيح محلياً.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> resetCurrent(int id, String todayKey) async {
    try {
      await (_db.update(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).write(
        TasbihCountersCompanion(
          currentCount: const Value(0),
          laps: const Value(0),
          lastUpdatedDate: Value(todayKey),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر تصفير العداد الحالي.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> resetAllCounts(int id, String todayKey) async {
    try {
      await (_db.update(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).write(
        TasbihCountersCompanion(
          currentCount: const Value(0),
          laps: const Value(0),
          todayCount: const Value(0),
          totalCount: const Value(0),
          lastUpdatedDate: Value(todayKey),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر تصفير إجمالي التسبيح.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> updateTarget(int id, int target) async {
    if (!TasbihCounterModel.supportedTargets.contains(target)) {
      return const Err(ValidationFailure(message: 'قيمة الهدف غير مدعومة.'));
    }
    try {
      final row = await (_db.select(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null) {
        return const Err(ValidationFailure(message: 'تعذّر العثور على الذكر.'));
      }
      final clampedCurrent = target > 0 && row.currentCount >= target
          ? 0
          : row.currentCount;
      await (_db.update(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).write(
        TasbihCountersCompanion(
          target: Value(target),
          currentCount: Value(clampedCurrent),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر تحديث الهدف المحدد.', cause: error),
      );
    }
  }

  @override
  Future<Result<int>> createCustom({
    required String titleAr,
    required int target,
  }) async {
    final trimmed = titleAr.trim();
    if (trimmed.isEmpty) {
      return const Err(
        ValidationFailure(message: 'يرجى كتابة نص الذكر قبل الحفظ.'),
      );
    }
    final safeTarget = target < 0 ? 0 : target;
    try {
      final existing = await (_db.select(_db.tasbihCounters)).get();
      final nextOrder = existing.isEmpty
          ? 1
          : existing.map((e) => e.sortOrder).reduce((a, b) => a > b ? a : b) +
                1;
      final id = await _db
          .into(_db.tasbihCounters)
          .insert(
            TasbihCountersCompanion.insert(
              titleAr: trimmed,
              target: Value(safeTarget),
              isPreset: const Value(false),
              sortOrder: Value(nextOrder),
            ),
          );
      return Success(id);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر إضافة الذكر المخصص.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> updateCustom({
    required int id,
    required String titleAr,
    required int target,
  }) async {
    final trimmed = titleAr.trim();
    if (trimmed.isEmpty) {
      return const Err(
        ValidationFailure(message: 'يرجى كتابة نص الذكر قبل الحفظ.'),
      );
    }
    final safeTarget = target < 0 ? 0 : target;
    try {
      final row = await (_db.select(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null || row.isPreset) {
        return const Err(
          ValidationFailure(message: 'لا يمكن تعديل نص الأذكار الافتراضية.'),
        );
      }
      final nextCurrent = safeTarget > 0 && row.currentCount >= safeTarget
          ? 0
          : row.currentCount;
      await (_db.update(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).write(
        TasbihCountersCompanion(
          titleAr: Value(trimmed),
          target: Value(safeTarget),
          currentCount: Value(nextCurrent),
        ),
      );
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر تعديل الذكر المخصص.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> deleteCustom(int id) async {
    try {
      final row = await (_db.select(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null || row.isPreset) {
        return const Err(
          ValidationFailure(message: 'لا يمكن حذف الأذكار الافتراضية.'),
        );
      }
      await (_db.delete(
        _db.tasbihCounters,
      )..where((t) => t.id.equals(id))).go();
      return const Success(null);
    } catch (error) {
      return Err(
        StorageFailure(message: 'تعذّر حذف الذكر المخصص.', cause: error),
      );
    }
  }

  TasbihCounterModel _mapRow(TasbihCounter row, String todayKey) {
    return TasbihCounterModel(
      id: row.id,
      titleAr: row.titleAr,
      target: row.target,
      currentCount: row.currentCount,
      laps: row.laps,
      todayCount: row.lastUpdatedDate == todayKey ? row.todayCount : 0,
      totalCount: row.totalCount,
      isPreset: row.isPreset,
      sortOrder: row.sortOrder,
    );
  }
}
