import 'dart:async';

import 'package:flutter/services.dart';

/// Contextual tactile feedback patterns honoring the user's global haptics toggle.
abstract final class WirdHaptics {
  /// Crisp subtle tap used for each Tasbih bead or Dhikr increment.
  static Future<void> tasbihTick({required bool enabled}) async {
    if (!enabled) {
      return;
    }
    await HapticFeedback.selectionClick();
  }

  /// Distinct double confirmation pulse when completing a Dhikr, goal, or Khatmah wird.
  static Future<void> completionPulse({required bool enabled}) async {
    if (!enabled) {
      return;
    }
    await HapticFeedback.mediumImpact();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await HapticFeedback.lightImpact();
  }

  /// Crisp alignment tick fired when Qibla compass locks within ±2° of Kaaba bearing.
  static Future<void> qiblaAligned({required bool enabled}) async {
    if (!enabled) {
      return;
    }
    await HapticFeedback.heavyImpact();
  }
}
