import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/result.dart';
import '../../../core/providers/core_providers.dart';
import '../../adhkar/presentation/adhkar_providers.dart';
import '../data/drift_tasbih_repository.dart';
import '../domain/tasbih_entities.dart';
import '../domain/tasbih_repository.dart';

final tasbihRepositoryProvider = Provider<TasbihRepository>((ref) {
  return DriftTasbihRepository(ref.watch(appDatabaseProvider));
});

final tasbihSeedProvider = FutureProvider<Result<void>>((ref) {
  return ref.watch(tasbihRepositoryProvider).ensurePresets();
});

final tasbihCountersProvider = StreamProvider<List<TasbihCounterModel>>((ref) {
  ref.watch(tasbihSeedProvider);
  final repo = ref.watch(tasbihRepositoryProvider);
  final todayKey = ref.watch(todayDateKeyProvider);
  return repo.watchAll(todayKey);
});
