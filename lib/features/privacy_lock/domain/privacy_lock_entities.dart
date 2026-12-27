import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Private app sections that can be protected by Biometric / PIN Privacy Lock.
enum PrivacySection {
  worshipTracker('متتبع العبادات اليومي'),
  qadaTracker('متتبع القضاء'),
  tadabbur('دفتر التدبر');

  const PrivacySection(this.labelAr);
  final String labelAr;
}

/// Auto-relock timeout after app moves to background.
enum PrivacyLockTimeout {
  immediate(0, 'فوري عند مغادرة التطبيق'),
  oneMinute(60, 'بعد دقيقة واحدة'),
  fiveMinutes(300, 'بعد 5 دقائق');

  const PrivacyLockTimeout(this.seconds, this.labelAr);
  final int seconds;
  final String labelAr;

  static PrivacyLockTimeout fromKey(String? key) {
    return PrivacyLockTimeout.values.firstWhere(
      (t) => t.name == key,
      orElse: () => PrivacyLockTimeout.immediate,
    );
  }
}

/// Non-secret Privacy Lock configuration (stored separately from PIN hash/salt).
@immutable
final class PrivacyLockConfig {
  const PrivacyLockConfig({
    this.enabled = false,
    this.biometricEnabled = true,
    this.lockedSections = const <PrivacySection>{
      PrivacySection.worshipTracker,
      PrivacySection.qadaTracker,
      PrivacySection.tadabbur,
    },
    this.timeout = PrivacyLockTimeout.immediate,
  });

  factory PrivacyLockConfig.fromJson(Map<String, dynamic> json) {
    final rawSections = json['lockedSections'];
    final sections = <PrivacySection>{};
    if (rawSections is List) {
      for (final s in rawSections) {
        final match = PrivacySection.values.where((v) => v.name == s);
        sections.addAll(match);
      }
    }
    return PrivacyLockConfig(
      enabled: json['enabled'] == true,
      biometricEnabled: json['biometricEnabled'] != false,
      lockedSections: sections.isEmpty
          ? const <PrivacySection>{
              PrivacySection.worshipTracker,
              PrivacySection.qadaTracker,
              PrivacySection.tadabbur,
            }
          : sections,
      timeout: PrivacyLockTimeout.fromKey(json['timeout'] as String?),
    );
  }

  final bool enabled;
  final bool biometricEnabled;
  final Set<PrivacySection> lockedSections;
  final PrivacyLockTimeout timeout;

  bool isSectionLocked(PrivacySection section) =>
      enabled && lockedSections.contains(section);

  PrivacyLockConfig copyWith({
    bool? enabled,
    bool? biometricEnabled,
    Set<PrivacySection>? lockedSections,
    PrivacyLockTimeout? timeout,
  }) {
    return PrivacyLockConfig(
      enabled: enabled ?? this.enabled,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      lockedSections: lockedSections ?? this.lockedSections,
      timeout: timeout ?? this.timeout,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'biometricEnabled': biometricEnabled,
    'lockedSections': lockedSections.map((s) => s.name).toList(growable: false),
    'timeout': timeout.name,
  };
}

/// Cryptographic SHA-256 + per-user random salt PIN verifier.
/// Never stores or logs the plaintext PIN.
abstract final class PinCrypto {
  static final RegExp _pinRegex = RegExp(r'^\d{4,6}$');

  static bool isValidPin(String pin) => _pinRegex.hasMatch(pin.trim());

  static String generateSalt({int byteLength = 16}) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String hashPin(String pin, String salt) {
    final payload = utf8.encode('$salt:${pin.trim()}');
    return sha256.convert(payload).toString();
  }

  /// Constant-time string comparison preventing timing leaks.
  static bool verifyPin({
    required String pin,
    required String salt,
    required String expectedHash,
  }) {
    if (!isValidPin(pin) || salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    final actual = utf8.encode(hashPin(pin, salt));
    final expected = utf8.encode(expectedHash);
    if (actual.length != expected.length) {
      return false;
    }
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  }

  /// Pure auto-relock decision based on background duration vs [timeout].
  static bool shouldRelock({
    required DateTime? backgroundedAt,
    required DateTime resumedAt,
    required PrivacyLockTimeout timeout,
  }) {
    if (backgroundedAt == null) return false;
    if (timeout == PrivacyLockTimeout.immediate) return true;
    final elapsed = resumedAt.difference(backgroundedAt);
    return elapsed.inSeconds >= timeout.seconds;
  }
}
