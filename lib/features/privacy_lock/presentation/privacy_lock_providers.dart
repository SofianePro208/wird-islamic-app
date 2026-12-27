import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/biometric_auth_service.dart';
import '../data/privacy_lock_repository.dart';
import '../domain/privacy_lock_entities.dart';

final privacyLockRepositoryProvider = Provider<PrivacyLockRepository>((ref) {
  return PrivacyLockRepository(ref.watch(sharedPreferencesProvider));
});

final biometricAuthServiceProvider = Provider<BiometricAuthService>((ref) {
  return LocalBiometricAuthService();
});

@immutable
final class PrivacyLockState {
  const PrivacyLockState({
    this.config = const PrivacyLockConfig(),
    this.hasPin = false,
    this.isUnlocked = false,
    this.backgroundedAt,
  });

  final PrivacyLockConfig config;
  final bool hasPin;
  final bool isUnlocked;
  final DateTime? backgroundedAt;

  bool isSectionBlocked(PrivacySection section) =>
      config.isSectionLocked(section) && hasPin && !isUnlocked;

  PrivacyLockState copyWith({
    PrivacyLockConfig? config,
    bool? hasPin,
    bool? isUnlocked,
    DateTime? backgroundedAt,
    bool clearBackgroundedAt = false,
  }) {
    return PrivacyLockState(
      config: config ?? this.config,
      hasPin: hasPin ?? this.hasPin,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      backgroundedAt: clearBackgroundedAt
          ? null
          : (backgroundedAt ?? this.backgroundedAt),
    );
  }
}

final class PrivacyLockNotifier extends Notifier<PrivacyLockState> {
  @override
  PrivacyLockState build() {
    final repo = ref.watch(privacyLockRepositoryProvider);
    final config = repo.loadConfig();
    final hasPin = repo.hasPin();
    return PrivacyLockState(
      config: config,
      hasPin: hasPin,
      isUnlocked: !config.enabled || !hasPin,
    );
  }

  Future<bool> enableWithPin(String pin) async {
    final repo = ref.read(privacyLockRepositoryProvider);
    final saved = await repo.setPin(pin);
    if (!saved) return false;
    final nextConfig = state.config.copyWith(enabled: true);
    await repo.saveConfig(nextConfig);
    state = PrivacyLockState(
      config: nextConfig,
      hasPin: true,
      isUnlocked: true,
    );
    return true;
  }

  Future<bool> changePin(String newPin) async {
    final repo = ref.read(privacyLockRepositoryProvider);
    final saved = await repo.setPin(newPin);
    if (!saved) return false;
    state = state.copyWith(hasPin: true, isUnlocked: true);
    return true;
  }

  Future<void> disableLock() async {
    final repo = ref.read(privacyLockRepositoryProvider);
    final nextConfig = state.config.copyWith(enabled: false);
    await repo.saveConfig(nextConfig);
    await repo.clearPin();
    state = PrivacyLockState(config: nextConfig, isUnlocked: true);
  }

  Future<void> updateConfig(PrivacyLockConfig config) async {
    await ref.read(privacyLockRepositoryProvider).saveConfig(config);
    state = state.copyWith(config: config);
  }

  bool unlockWithPin(String pin) {
    final ok = ref.read(privacyLockRepositoryProvider).verifyPin(pin);
    if (ok) {
      state = state.copyWith(isUnlocked: true, clearBackgroundedAt: true);
    }
    return ok;
  }

  Future<bool> unlockWithBiometric() async {
    if (!state.config.biometricEnabled) return false;
    final auth = ref.read(biometricAuthServiceProvider);
    final available = await auth.isAvailable();
    if (!available) return false;
    final ok = await auth.authenticate(
      reason: 'تحقق من هويتك لفتح الأقسام الخاصة في تطبيق وِرد',
    );
    if (ok && ref.mounted) {
      state = state.copyWith(isUnlocked: true, clearBackgroundedAt: true);
    }
    return ok;
  }

  void lockNow() {
    if (!state.config.enabled || !state.hasPin) return;
    state = state.copyWith(isUnlocked: false);
  }

  void markBackgrounded(DateTime now) {
    if (!state.config.enabled || !state.hasPin) return;
    state = state.copyWith(backgroundedAt: now);
  }

  void handleResumed(DateTime now) {
    if (!state.config.enabled || !state.hasPin) return;
    if (PinCrypto.shouldRelock(
      backgroundedAt: state.backgroundedAt,
      resumedAt: now,
      timeout: state.config.timeout,
    )) {
      state = state.copyWith(isUnlocked: false, clearBackgroundedAt: true);
    } else {
      state = state.copyWith(clearBackgroundedAt: true);
    }
  }
}

final privacyLockProvider =
    NotifierProvider<PrivacyLockNotifier, PrivacyLockState>(
      PrivacyLockNotifier.new,
    );
