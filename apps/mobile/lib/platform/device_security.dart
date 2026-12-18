import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricKind { none, face, fingerprint, other }

/// Biometric prompt. A successful prompt only unlocks a key the app already stores; see
/// `Vault.withMnemonicBiometric` and docs/SECURITY.md for what that does and does not protect.
abstract interface class BiometricGate {
  Future<BiometricKind> available();
  Future<bool> authenticate(String reason);
}

class LocalAuthGate implements BiometricGate {
  final _auth = LocalAuthentication();

  @override
  Future<BiometricKind> available() async {
    try {
      if (!await _auth.isDeviceSupported() || !await _auth.canCheckBiometrics) {
        return BiometricKind.none;
      }
      final types = await _auth.getAvailableBiometrics();
      if (types.isEmpty) return BiometricKind.none;
      if (types.contains(BiometricType.face)) return BiometricKind.face;
      if (types.contains(BiometricType.fingerprint)) {
        return BiometricKind.fingerprint;
      }
      return BiometricKind.other;
    } catch (_) {
      return BiometricKind.none;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}

/// Blocks screenshots and screen recording of the current screen on Android (FLAG_SECURE via
/// `MainActivity`). iOS has no equivalent API; the app instead covers its content when it leaves
/// the foreground (see `PrivacyShield`).
class SecureScreen {
  const SecureScreen();

  static const _channel = MethodChannel('monvex/secure_screen');

  Future<void> enable() => _call('enable');

  Future<void> disable() => _call('disable');

  Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // iOS, tests and platforms without the channel.
    } on PlatformException {
      // Never block the flow because the flag could not be set.
    }
  }
}
