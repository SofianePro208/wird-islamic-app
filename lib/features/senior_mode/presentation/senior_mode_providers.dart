import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../domain/arabic_tts_service.dart';

/// Persists Senior & Accessibility Mode flag in [SharedPreferences] so it is
/// automatically included in JSON backups and restores.
final class SeniorModeNotifier extends Notifier<bool> {
  static const String storageKey = 'senior_mode_enabled_v1';

  @override
  bool build() {
    return ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;
  }

  Future<void> setEnabled({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }

  Future<void> toggle() => setEnabled(enabled: !state);
}

final seniorModeProvider = NotifierProvider<SeniorModeNotifier, bool>(
  SeniorModeNotifier.new,
);

/// Injectable Arabic TTS service (overridden in tests for missing-engine cases).
final arabicTtsServiceProvider = Provider<ArabicTtsService>((ref) {
  return NativeArabicTtsService(ref.watch(wirdPlatformBridgeProvider));
});

/// Cached check of whether an Arabic TTS engine/voice is installed on-device.
final arabicTtsAvailableProvider = FutureProvider<bool>((ref) async {
  try {
    return await ref.watch(arabicTtsServiceProvider).isAvailable();
  } on Object {
    return false;
  }
});
