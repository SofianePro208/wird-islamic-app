import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/result.dart';
import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/drift_adhkar_repository.dart';
import '../domain/adhkar_entities.dart';
import '../domain/adhkar_repository.dart';

/// Formats a calendar day as `yyyy-MM-dd` for daily Adhkar/Tasbih rollover.
String formatDailyKey(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

final todayDateKeyProvider = Provider<String>((ref) {
  final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
  return formatDailyKey(now);
});

final adhkarRepositoryProvider = Provider<AdhkarRepository>((ref) {
  return DriftAdhkarRepository(ref.watch(appDatabaseProvider));
});

final adhkarSeedProvider = FutureProvider<Result<int>>((ref) {
  return ref.watch(adhkarRepositoryProvider).ensureSeeded();
});

final adhkarDailySummaryProvider = StreamProvider<AdhkarDailySummary>((ref) {
  ref.watch(adhkarSeedProvider);
  final repo = ref.watch(adhkarRepositoryProvider);
  final todayKey = ref.watch(todayDateKeyProvider);
  return repo.watchDailySummary(todayKey);
});

final adhkarItemsProvider = StreamProvider.family<List<AdhkarItemModel>, int>((
  ref,
  categoryId,
) {
  ref.watch(adhkarSeedProvider);
  final repo = ref.watch(adhkarRepositoryProvider);
  final todayKey = ref.watch(todayDateKeyProvider);
  return repo.watchItemsInCategory(categoryId, todayKey);
});

final adhkarFavoritesProvider = StreamProvider<List<AdhkarItemModel>>((ref) {
  ref.watch(adhkarSeedProvider);
  final repo = ref.watch(adhkarRepositoryProvider);
  final todayKey = ref.watch(todayDateKeyProvider);
  return repo.watchFavorites(todayKey);
});
