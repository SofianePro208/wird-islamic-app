import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/core_providers.dart';

/// User's preferred Mushaf viewing style chosen in Onboarding or Settings.
enum PreferredMushafStyle {
  text('text', 'المصحف النصي (رسم عثماني مرن)'),
  scanned('scanned', 'المصحف الورقي المصوّر');

  const PreferredMushafStyle(this.storageValue, this.labelAr);
  final String storageValue;
  final String labelAr;

  static PreferredMushafStyle fromStorage(String? value) {
    if (value == scanned.storageValue) {
      return scanned;
    }
    return text;
  }
}

/// Persists Onboarding completion and safely skips Onboarding automatically for
/// existing users upgrading from v2.0.0 who already have saved preferences.
final class OnboardingCompletedNotifier extends Notifier<bool> {
  static const String storageKey = 'onboarding_completed_v1';

  /// Returns `true` only on a genuinely fresh install (or after explicit replay).
  static bool shouldShowOnboarding(SharedPreferences prefs) {
    final explicitFlag = prefs.getBool(storageKey);
    if (explicitFlag != null) {
      return !explicitFlag;
    }
    final hasExistingData = prefs.getKeys().any((key) => key != storageKey);
    return !hasExistingData;
  }

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return !shouldShowOnboarding(prefs);
  }

  Future<void> complete() async {
    state = true;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, true);
  }

  Future<void> resetForReplay() async {
    state = false;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, false);
  }
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingCompletedNotifier, bool>(
      OnboardingCompletedNotifier.new,
    );

/// Persists preferred default Mushaf style (`text` vs `scanned`) in
/// [SharedPreferences] so Backup/Restore preserves it automatically.
final class PreferredMushafStyleNotifier
    extends Notifier<PreferredMushafStyle> {
  static const String storageKey = 'preferred_mushaf_style_v1';

  @override
  PreferredMushafStyle build() {
    return PreferredMushafStyle.fromStorage(
      ref.watch(sharedPreferencesProvider).getString(storageKey),
    );
  }

  Future<void> select(PreferredMushafStyle style) async {
    state = style;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, style.storageValue);
  }
}

final preferredMushafStyleProvider =
    NotifierProvider<PreferredMushafStyleNotifier, PreferredMushafStyle>(
      PreferredMushafStyleNotifier.new,
    );
