import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Key-value storage for secrets. Production uses the platform keystore; tests use [MemorySecureStore].
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// iOS Keychain with `WhenUnlockedThisDeviceOnly` (not synced, not restored to another device) and
/// Android storage encrypted with AES-GCM under a key wrapped by the Android Keystore.
///
/// Items are readable by the app process whenever the device is unlocked, so nothing here may be
/// enough on its own to open the wallet. The key released by biometrics lives in [BiometricKeyStore].
class PlatformSecureStore implements SecureStore {
  PlatformSecureStore()
    : _storage = const FlutterSecureStorage(
        // Never wipe the store silently on a decryption error: that would delete the encrypted
        // recovery phrase. An error surfaces to the user instead.
        aOptions: AndroidOptions(resetOnError: false),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.unlocked_this_device,
          synchronizable: false,
        ),
      );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Thrown when the system refused to release or store the biometric key.
class BiometricKeyException implements Exception {
  const BiometricKeyException({this.invalidated = false});

  /// The key is gone for good, for example because a new fingerprint was added.
  final bool invalidated;
}

/// Holds one secret that the operating system releases only after a biometric match.
///
/// The check is made by the platform, not by app code: without a match the bytes cannot be read,
/// even by this process.
abstract interface class BiometricKeyStore {
  Future<void> write(String value);

  /// Shows the system prompt. Null when nothing is stored.
  Future<String?> read();
  Future<void> delete();
}

/// * Android: AES-GCM under a Keystore key that needs a strong (class 3) biometric for every use.
///   Android removes the key when a new biometric is enrolled. Android 9 or later.
/// * iOS: a Keychain item with `biometryCurrentSet`. It becomes unreadable when Face ID or Touch ID
///   enrolment changes, and never leaves this device. The Secure Enclave is requested; the plugin
///   falls back to a normal Keychain item with the same access rule on hardware without one, so the
///   app must not promise hardware protection.
class PlatformBiometricKeyStore implements BiometricKeyStore {
  PlatformBiometricKeyStore({
    required String title,
    required String subtitle,
    required String cancel,
  }) : _storage = FlutterSecureStorage(
         aOptions: AndroidOptions.biometric(
           resetOnError: false,
           enforceBiometrics: true,
           requireBiometricsPerOperation: true,
           biometricType: AndroidBiometricType.strongBiometricOnly,
           storageNamespace: 'monvex_biometric',
           biometricPromptTitle: title,
           biometricPromptSubtitle: subtitle,
           biometricPromptNegativeButton: cancel,
         ),
         iOptions: const IOSOptions(
           accountName: 'monvex.biometric',
           accessibility: KeychainAccessibility.unlocked_this_device,
           synchronizable: false,
           accessControlFlags: [AccessControlFlag.biometryCurrentSet],
           useSecureEnclave: true,
         ),
       );

  static const _key = 'monvex.bio.kek.v2';
  final FlutterSecureStorage _storage;

  @override
  Future<void> write(String value) => _guard(() async {
    await _storage.delete(key: _key);
    await _storage.write(key: _key, value: value);
  });

  @override
  Future<String?> read() => _guard(() => _storage.read(key: _key));

  @override
  Future<void> delete() => _guard(() => _storage.delete(key: _key));

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PlatformException catch (e) {
      final text = '${e.code} ${e.message}'.toLowerCase();
      throw BiometricKeyException(invalidated: text.contains('invalidated'));
    }
  }
}

class MemoryBiometricKeyStore implements BiometricKeyStore {
  String? value;

  /// Simulates a cancelled prompt or a non-matching finger.
  bool refuse = false;
  bool invalidated = false;
  int prompts = 0;

  void _prompt() {
    prompts++;
    if (refuse || invalidated) {
      throw BiometricKeyException(invalidated: invalidated);
    }
  }

  @override
  Future<void> write(String v) async {
    _prompt();
    value = v;
  }

  @override
  Future<String?> read() async {
    if (value == null) return null;
    _prompt();
    return value;
  }

  @override
  Future<void> delete() async => value = null;
}

class MemorySecureStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
