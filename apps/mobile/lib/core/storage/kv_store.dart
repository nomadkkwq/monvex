import 'package:shared_preferences/shared_preferences.dart';

/// Non-secret app state (settings, demo ledger, local activity). Secrets go to `SecureStore`.
abstract interface class KvStore {
  String? getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

class PrefsKvStore implements KvStore {
  PrefsKvStore._(this._prefs);

  static Future<PrefsKvStore> open() async => PrefsKvStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  final SharedPreferencesWithCache _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class MemoryKvStore implements KvStore {
  MemoryKvStore([Map<String, String>? initial]) : values = {...?initial};
  final Map<String, String> values;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}
