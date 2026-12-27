import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../domain/home_layout.dart';

/// Manages the user's customizable Home Dashboard layout persisted in
/// [SharedPreferences] (auto-included in Backup/Restore).
final class HomeLayoutNotifier extends Notifier<HomeLayoutConfig> {
  @override
  HomeLayoutConfig build() {
    final raw = ref
        .watch(sharedPreferencesProvider)
        .getString(HomeLayoutConfig.storageKey);
    return HomeLayoutConfig.fromJsonString(raw);
  }

  Future<void> _save(HomeLayoutConfig next) async {
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        .setString(HomeLayoutConfig.storageKey, next.toJsonString());
  }

  Future<void> setVisible(HomeCardId id, {required bool visible}) {
    return _save(state.toggleVisibility(id, visible: visible));
  }

  Future<void> reorder(
    int oldIndex,
    int newIndex, {
    bool alreadyAdjusted = false,
  }) {
    return _save(
      state.reorder(oldIndex, newIndex, alreadyAdjusted: alreadyAdjusted),
    );
  }

  Future<void> resetDefaults() {
    return _save(HomeLayoutConfig.defaults());
  }
}

final homeLayoutProvider =
    NotifierProvider<HomeLayoutNotifier, HomeLayoutConfig>(
      HomeLayoutNotifier.new,
    );
