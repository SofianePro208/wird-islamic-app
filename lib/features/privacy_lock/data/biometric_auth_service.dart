import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// Injectable biometric authentication contract for unit testing.
abstract interface class BiometricAuthService {
  Future<bool> isAvailable();
  Future<bool> authenticate({required String reason});
}

/// Real `local_auth: ^3.0.4` implementation using Android `BiometricPrompt`
/// (requires `AudioServiceFragmentActivity` / `FlutterFragmentActivity`).
final class LocalBiometricAuthService implements BiometricAuthService {
  LocalBiometricAuthService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported && canCheck;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }
}
