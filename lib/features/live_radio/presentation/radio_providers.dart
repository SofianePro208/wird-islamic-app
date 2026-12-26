import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/core_providers.dart';

/// Persists favorite live radio station IDs inside `SharedPreferences`
/// so Backup & Restore captures them automatically.
final class RadioFavoritesRepository {
  const RadioFavoritesRepository(this._prefs);

  static const String storageKey = 'radio_favorite_ids_v1';
  final SharedPreferences _prefs;

  Set<String> load() {
    final list = _prefs.getStringList(storageKey) ?? const <String>[];
    return Set<String>.unmodifiable(list);
  }

  Future<void> save(Set<String> ids) async {
    final sorted = ids.toList()..sort();
    await _prefs.setStringList(storageKey, sorted);
  }
}

final radioFavoritesRepositoryProvider = Provider<RadioFavoritesRepository>((
  ref,
) {
  return RadioFavoritesRepository(ref.watch(sharedPreferencesProvider));
});

final class RadioFavoritesController extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(radioFavoritesRepositoryProvider).load();

  Future<void> toggle(String stationId) async {
    final next = Set<String>.from(state);
    if (!next.add(stationId)) {
      next.remove(stationId);
    }
    await ref.read(radioFavoritesRepositoryProvider).save(next);
    if (!ref.mounted) {
      return;
    }
    state = Set<String>.unmodifiable(next);
  }
}

final radioFavoritesProvider =
    NotifierProvider<RadioFavoritesController, Set<String>>(
      RadioFavoritesController.new,
    );
