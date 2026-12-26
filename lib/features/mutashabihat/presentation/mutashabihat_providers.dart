import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/mutashabihat_repository.dart';
import '../domain/mutashabihat_entities.dart';

final mutashabihatRepositoryProvider = Provider<MutashabihatRepository>((ref) {
  return MutashabihatRepository();
});

final mutashabihatIndexProvider = FutureProvider<MutashabihatIndex>((
  ref,
) async {
  return ref.watch(mutashabihatRepositoryProvider).loadIndex();
});

/// Persists whether the subtle Mutashabihat icon appears next to matching ayahs.
final class ShowMutashabihatIconNotifier extends Notifier<bool> {
  static const String storageKey = 'quran_show_mutashabihat_icon';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? true;

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

final showMutashabihatIconProvider =
    NotifierProvider<ShowMutashabihatIconNotifier, bool>(
      ShowMutashabihatIconNotifier.new,
    );
