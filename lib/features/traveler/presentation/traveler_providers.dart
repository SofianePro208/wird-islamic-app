import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';

/// Persists Traveler Mode toggle (included automatically in Backup/Restore).
final class TravelerModeNotifier extends Notifier<bool> {
  static const String storageKey = 'traveler_mode_enabled_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

final travelerModeProvider = NotifierProvider<TravelerModeNotifier, bool>(
  TravelerModeNotifier.new,
);
