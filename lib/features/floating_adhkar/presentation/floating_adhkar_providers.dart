import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../prayer_times/presentation/prayer_providers.dart';
import '../data/floating_adhkar_repository.dart';
import '../domain/floating_adhkar_entities.dart';

final floatingAdhkarRepositoryProvider = Provider<FloatingAdhkarRepository>((
  ref,
) {
  return FloatingAdhkarRepository(ref.watch(sharedPreferencesProvider));
});

/// Combined state for the floating adhkar overlay settings screen.
@immutable
final class FloatingAdhkarState {
  const FloatingAdhkarState({
    required this.config,
    this.hasOverlayPermission = false,
    this.isCheckingPermission = false,
  });

  final FloatingAdhkarConfig config;
  final bool hasOverlayPermission;
  final bool isCheckingPermission;

  FloatingAdhkarState copyWith({
    FloatingAdhkarConfig? config,
    bool? hasOverlayPermission,
    bool? isCheckingPermission,
  }) {
    return FloatingAdhkarState(
      config: config ?? this.config,
      hasOverlayPermission: hasOverlayPermission ?? this.hasOverlayPermission,
      isCheckingPermission: isCheckingPermission ?? this.isCheckingPermission,
    );
  }
}

/// Manages local persistence, `SYSTEM_ALERT_WINDOW` checks, native scheduling,
/// and instant preview of the floating Dhikr overlay card.
final class FloatingAdhkarController extends Notifier<FloatingAdhkarState> {
  @override
  FloatingAdhkarState build() {
    final config = ref.watch(floatingAdhkarRepositoryProvider).load();
    unawaited(Future<void>.microtask(refreshPermission));
    return FloatingAdhkarState(config: config);
  }

  Future<void> refreshPermission() async {
    state = state.copyWith(isCheckingPermission: true);
    final granted = await ref
        .read(wirdPlatformBridgeProvider)
        .hasOverlayPermission();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      hasOverlayPermission: granted,
      isCheckingPermission: false,
    );
    if (state.config.enabled && granted) {
      await ref
          .read(wirdPlatformBridgeProvider)
          .configureFloatingAdhkar(state.config.toNativePayload());
    }
  }

  Future<void> openOverlayPermissionSettings() async {
    await ref.read(wirdPlatformBridgeProvider).requestOverlayPermission();
  }

  Future<void> updateConfig(FloatingAdhkarConfig next) async {
    await ref.read(floatingAdhkarRepositoryProvider).save(next);
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(config: next);
    await ref
        .read(wirdPlatformBridgeProvider)
        .configureFloatingAdhkar(next.toNativePayload());
  }

  Future<bool> setEnabled({required bool enabled}) async {
    if (enabled && !state.hasOverlayPermission) {
      final granted = await ref
          .read(wirdPlatformBridgeProvider)
          .hasOverlayPermission();
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(hasOverlayPermission: granted);
      if (!granted) {
        return false;
      }
    }
    await updateConfig(state.config.copyWith(enabled: enabled));
    return true;
  }

  Future<void> toggleCategory(FloatingDhikrCategory category) async {
    final updated = Set<FloatingDhikrCategory>.from(state.config.categories);
    if (updated.contains(category)) {
      if (updated.length <= 1) {
        return;
      }
      updated.remove(category);
    } else {
      updated.add(category);
    }
    await updateConfig(state.config.copyWith(categories: updated));
  }

  Future<bool> previewNow() async {
    final granted = await ref
        .read(wirdPlatformBridgeProvider)
        .hasOverlayPermission();
    if (!ref.mounted) {
      return false;
    }
    state = state.copyWith(hasOverlayPermission: granted);
    if (!granted) {
      return false;
    }
    return ref
        .read(wirdPlatformBridgeProvider)
        .previewFloatingAdhkar(state.config.toNativePayload());
  }
}

final floatingAdhkarProvider =
    NotifierProvider<FloatingAdhkarController, FloatingAdhkarState>(
      FloatingAdhkarController.new,
    );
