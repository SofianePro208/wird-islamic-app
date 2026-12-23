import '../../../core/errors/result.dart';
import 'tasbih_entities.dart';

/// Persistent local repository contract for electronic Tasbih counters.
abstract interface class TasbihRepository {
  /// Idempotently inserts the default Arabic presets when table is empty.
  Future<Result<void>> ensurePresets();

  /// Streams all counters with `todayCount` normalized for [todayKey] (`yyyy-MM-dd`).
  Stream<List<TasbihCounterModel>> watchAll(String todayKey);

  /// Atomically increments and persists current, today, lap, and lifetime counts.
  Future<Result<TasbihTapResult>> increment(int id, String todayKey);

  /// Resets only `currentCount` and `laps` while preserving `totalCount`.
  Future<Result<void>> resetCurrent(int id, String todayKey);

  /// Resets current, laps, today, and lifetime totals for [id].
  Future<Result<void>> resetAllCounts(int id, String todayKey);

  Future<Result<void>> updateTarget(int id, int target);

  Future<Result<int>> createCustom({
    required String titleAr,
    required int target,
  });

  Future<Result<void>> updateCustom({
    required int id,
    required String titleAr,
    required int target,
  });

  Future<Result<void>> deleteCustom(int id);
}
