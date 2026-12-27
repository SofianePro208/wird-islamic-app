import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/privacy_lock_entities.dart';

/// Persists Privacy Lock config and salted SHA-256 PIN hash locally.
/// All three keys are strictly excluded from BackupService export.
final class PrivacyLockRepository {
  const PrivacyLockRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String configKey = 'privacy_lock_config_v1';
  static const String pinHashKey = 'privacy_lock_pin_hash_v1';
  static const String pinSaltKey = 'privacy_lock_pin_salt_v1';

  PrivacyLockConfig loadConfig() {
    final raw = _prefs.getString(configKey);
    if (raw == null || raw.trim().isEmpty) {
      return const PrivacyLockConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return PrivacyLockConfig.fromJson(Map<String, dynamic>.from(decoded));
      }
    } on Object {
      // Safe fallback.
    }
    return const PrivacyLockConfig();
  }

  Future<void> saveConfig(PrivacyLockConfig config) async {
    await _prefs.setString(configKey, jsonEncode(config.toJson()));
  }

  bool hasPin() {
    final hash = _prefs.getString(pinHashKey);
    final salt = _prefs.getString(pinSaltKey);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  Future<bool> setPin(String pin) async {
    if (!PinCrypto.isValidPin(pin)) return false;
    final salt = PinCrypto.generateSalt();
    final hash = PinCrypto.hashPin(pin, salt);
    await _prefs.setString(pinSaltKey, salt);
    await _prefs.setString(pinHashKey, hash);
    return true;
  }

  bool verifyPin(String pin) {
    final salt = _prefs.getString(pinSaltKey) ?? '';
    final hash = _prefs.getString(pinHashKey) ?? '';
    return PinCrypto.verifyPin(pin: pin, salt: salt, expectedHash: hash);
  }

  Future<void> clearPin() async {
    await _prefs.remove(pinSaltKey);
    await _prefs.remove(pinHashKey);
  }
}
