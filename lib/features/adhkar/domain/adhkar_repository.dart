import '../../../core/errors/result.dart';
import 'adhkar_entities.dart';

/// Offline repository contract for bundled Hisn al-Muslim Adhkar.
abstract interface class AdhkarRepository {
  /// Idempotently populates categories and items from `assets/data/adhkar_hisn.json`
  /// without overwriting user progress or favorites.
  Future<Result<int>> ensureSeeded();

  /// Streams all categories with daily progress resolved for [todayKey] (`yyyy-MM-dd`).
  Stream<AdhkarDailySummary> watchDailySummary(String todayKey);

  /// Streams items belonging to [categoryId] with daily counts resolved for [todayKey].
  Stream<List<AdhkarItemModel>> watchItemsInCategory(
    int categoryId,
    String todayKey,
  );

  /// Streams favorited items across all categories.
  Stream<List<AdhkarItemModel>> watchFavorites(String todayKey);

  /// Searches across all Adhkar text, virtues, and references using Arabic normalization.
  Future<Result<List<AdhkarItemModel>>> searchItems(
    String query,
    String todayKey,
  );

  /// Increments [itemId]'s daily counter up to its `targetCount`.
  /// Returns `true` when the tap completes this dhikr.
  Future<Result<bool>> incrementItem(int itemId, String todayKey);

  Future<Result<void>> resetItem(int itemId, String todayKey);

  Future<Result<void>> resetCategory(int categoryId, String todayKey);

  Future<Result<bool>> toggleFavorite(int itemId);
}
