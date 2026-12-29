import 'package:flutter/foundation.dart';

/// Central runtime capability matrix preventing unsupported platform channel
/// calls and hiding Android-exclusive UI controls when running on iOS.
final class PlatformCapabilities {
  const PlatformCapabilities({required this.platform});

  final TargetPlatform platform;

  static const int maxIosPendingNotifications = 60;

  bool get isAndroid => platform == TargetPlatform.android;
  bool get isIOS => platform == TargetPlatform.iOS;

  /// Android-exclusive features hidden gracefully on iOS.
  bool get supportsFloatingAdhkar => isAndroid;
  bool get supportsMosqueAutoDnd => isAndroid;
  bool get supportsHomeWidgets => isAndroid;
  bool get supportsQuickSettingsTiles => isAndroid;
  bool get supportsBatteryOptimization => isAndroid;
  bool get supportsMaterialYou => isAndroid;
  bool get supportsAndroidExactAlarms => isAndroid;
  bool get supportsOngoingCountdownNotification => isAndroid;
  bool get supportsSafFilePicker => isAndroid;

  /// Apple platform constraints.
  bool get supportsIosNotificationCap => isIOS;

  /// Cross-platform native capabilities backed by Kotlin (Android) and Swift (iOS).
  bool get supportsNativeCompass => isAndroid || isIOS;
  bool get supportsNativeAdhanPreview => isAndroid || isIOS;
  bool get supportsNativeGallerySave => isAndroid || isIOS;
  bool get supportsNativeArabicTts => isAndroid || isIOS;
  bool get supportsNearbyMosquesMap => isAndroid || isIOS;
  bool get supportsKeepScreenOn => isAndroid || isIOS;

  /// Resolves capabilities for the active runtime (respects
  /// `debugDefaultTargetPlatformOverride` in automated tests).
  static PlatformCapabilities current() =>
      PlatformCapabilities(platform: defaultTargetPlatform);

  /// Convenience static getters for concise call sites.
  static bool get currentIsAndroid => !kIsWeb && current().isAndroid;
  static bool get currentIsIOS => !kIsWeb && current().isIOS;
  static bool get currentSupportsFloatingAdhkar =>
      !kIsWeb && current().supportsFloatingAdhkar;
  static bool get currentSupportsMosqueAutoDnd =>
      !kIsWeb && current().supportsMosqueAutoDnd;
  static bool get currentSupportsHomeWidgets =>
      !kIsWeb && current().supportsHomeWidgets;
  static bool get currentSupportsMaterialYou =>
      !kIsWeb && current().supportsMaterialYou;
  static bool get currentSupportsOngoingCountdown =>
      !kIsWeb && current().supportsOngoingCountdownNotification;
  static bool get currentSupportsSafFilePicker =>
      !kIsWeb && current().supportsSafFilePicker;
  static bool get currentSupportsNativeCompass =>
      !kIsWeb && current().supportsNativeCompass;
}
