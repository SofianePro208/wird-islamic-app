import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wird_theme.dart';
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
    this.pendingEnableFloatingAdhkar = false,
    this.isCheckingPermission = false,
    this.notificationsMissingWarning = false,
  });

  final FloatingAdhkarConfig config;
  final bool hasOverlayPermission;
  final bool pendingEnableFloatingAdhkar;
  final bool isCheckingPermission;
  final bool notificationsMissingWarning;

  FloatingAdhkarState copyWith({
    FloatingAdhkarConfig? config,
    bool? hasOverlayPermission,
    bool? pendingEnableFloatingAdhkar,
    bool? isCheckingPermission,
    bool? notificationsMissingWarning,
  }) {
    return FloatingAdhkarState(
      config: config ?? this.config,
      hasOverlayPermission: hasOverlayPermission ?? this.hasOverlayPermission,
      pendingEnableFloatingAdhkar:
          pendingEnableFloatingAdhkar ?? this.pendingEnableFloatingAdhkar,
      isCheckingPermission: isCheckingPermission ?? this.isCheckingPermission,
      notificationsMissingWarning:
          notificationsMissingWarning ?? this.notificationsMissingWarning,
    );
  }
}

/// Manages local persistence, `SYSTEM_ALERT_WINDOW` checks, first-launch
/// auto-activation on resume (`pendingEnableFloatingAdhkar`), Quick Settings
/// tile sync, native scheduling, and instant preview of the floating Dhikr card.
final class FloatingAdhkarController extends Notifier<FloatingAdhkarState> {
  static const String pendingEnableKey = 'floating_adhkar_pending_enable_v1';

  @override
  FloatingAdhkarState build() {
    final config = ref.watch(floatingAdhkarRepositoryProvider).load();
    final pending =
        ref.watch(sharedPreferencesProvider).getBool(pendingEnableKey) ?? false;
    unawaited(Future<void>.microtask(refreshPermission));
    return FloatingAdhkarState(
      config: config,
      pendingEnableFloatingAdhkar: pending,
    );
  }

  int _activeThemePrimaryArgb() {
    final prefs = ref.read(userPreferencesProvider);
    final colors = WirdTheme.previewColors(prefs.themePalette, Brightness.dark);
    return colors.primary.toARGB32();
  }

  Future<void> _setPendingEnable(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(pendingEnableKey, value);
    if (ref.mounted) {
      state = state.copyWith(pendingEnableFloatingAdhkar: value);
    }
  }

  /// Checks overlay & notification permissions and automatically enables +
  /// shows an immediate floating Dhikr if the user returned from system
  /// settings after requesting activation (`pendingEnableFloatingAdhkar`).
  ///
  /// Returns `true` if auto-activation occurred on this resume.
  Future<bool> refreshPermission() async {
    state = state.copyWith(isCheckingPermission: true);
    final bridge = ref.read(wirdPlatformBridgeProvider);
    final granted = await bridge.hasOverlayPermission();
    final notifStatus = await ref
        .read(adhanNotificationServiceProvider)
        .getPermissionStatus();
    if (!ref.mounted) {
      return false;
    }

    final shouldAutoEnable = granted && state.pendingEnableFloatingAdhkar;
    state = state.copyWith(
      hasOverlayPermission: granted,
      isCheckingPermission: false,
      notificationsMissingWarning: !notifStatus.notificationsGranted,
    );

    if (shouldAutoEnable) {
      await _setPendingEnable(false);
      final next = state.config.copyWith(enabled: true);
      await updateConfig(next);
      // Show an immediate Dhikr card within ~400ms so the user sees it work right away.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 400), () async {
          if (ref.mounted) {
            await bridge.previewFloatingAdhkar(
              next.toNativePayload(themePrimaryArgb: _activeThemePrimaryArgb()),
            );
          }
        }),
      );
      return true;
    }

    if (state.config.enabled && granted) {
      await bridge.configureFloatingAdhkar(
        state.config.toNativePayload(
          themePrimaryArgb: _activeThemePrimaryArgb(),
        ),
      );
    }
    return false;
  }

  /// Marks `pendingEnableFloatingAdhkar = true` and opens Android overlay
  /// permission settings so returning automatically activates the service.
  Future<void> requestEnableAfterPermission() async {
    await _setPendingEnable(true);
    await ref.read(wirdPlatformBridgeProvider).requestOverlayPermission();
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
        .configureFloatingAdhkar(
          next.toNativePayload(themePrimaryArgb: _activeThemePrimaryArgb()),
        );
  }

  Future<bool> setEnabled({
    required bool enabled,
    bool showImmediatePreviewOnEnable = true,
  }) async {
    if (enabled && !state.hasOverlayPermission) {
      final granted = await ref
          .read(wirdPlatformBridgeProvider)
          .hasOverlayPermission();
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(hasOverlayPermission: granted);
      if (!granted) {
        await _setPendingEnable(true);
        return false;
      }
    }
    if (!enabled && state.pendingEnableFloatingAdhkar) {
      await _setPendingEnable(false);
    }
    final wasEnabled = state.config.enabled;
    final next = state.config.copyWith(enabled: enabled);
    await updateConfig(next);

    if (enabled && !wasEnabled && showImmediatePreviewOnEnable) {
      final notifStatus = await ref
          .read(adhanNotificationServiceProvider)
          .getPermissionStatus();
      if (ref.mounted) {
        state = state.copyWith(
          notificationsMissingWarning: !notifStatus.notificationsGranted,
        );
      }
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 350), () async {
          if (ref.mounted) {
            await ref
                .read(wirdPlatformBridgeProvider)
                .previewFloatingAdhkar(
                  next.toNativePayload(
                    themePrimaryArgb: _activeThemePrimaryArgb(),
                  ),
                );
          }
        }),
      );
    }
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
        .previewFloatingAdhkar(
          state.config.toNativePayload(
            themePrimaryArgb: _activeThemePrimaryArgb(),
          ),
        );
  }
}

final floatingAdhkarProvider =
    NotifierProvider<FloatingAdhkarController, FloatingAdhkarState>(
      FloatingAdhkarController.new,
    );
