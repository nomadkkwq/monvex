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
/// What this does not give: biometric binding. Items are readable by the app process whenever the
/// device is unlocked. See docs/SECURITY.md, "Mobile key storage".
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

class MemorySecureStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
