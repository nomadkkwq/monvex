import 'dart:convert';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../config/constants.dart';
import '../core/api/api_client.dart';
import '../core/chain/btc_client.dart';
import '../core/chain/eth_client.dart';
import '../core/chain/tron_client.dart';
import '../core/chain/wallet_backend.dart';
import '../core/demo/demo_ledger.dart';
import '../core/net/http.dart';
import '../core/security/secure_store.dart';
import '../core/security/vault.dart';
import '../core/storage/kv_store.dart';
import '../l10n/app_localizations.dart';
import '../platform/device_security.dart';

/// Overridden in `main()` with the opened [PrefsKvStore], and in tests with [MemoryKvStore].
final kvStoreProvider = Provider<KvStore>(
  (ref) => throw UnimplementedError('kvStoreProvider must be overridden'),
);
final secureStoreProvider = Provider<SecureStore>(
  (ref) => PlatformSecureStore(),
);
final vaultProvider = Provider<Vault>(
  (ref) =>
      Vault(ref.watch(secureStoreProvider), ref.watch(biometricKeyProvider)),
);

/// The system draws the biometric prompt, so its texts have to be known up front.
final biometricKeyProvider = Provider<BiometricKeyStore>((ref) {
  final code =
      ref.read(settingsProvider).locale ??
      PlatformDispatcher.instance.locale.languageCode;
  final l = lookupAppLocalizations(
    AppLocalizations.supportedLocales.firstWhere(
      (x) => x.languageCode == code,
      orElse: () => const Locale('en'),
    ),
  );
  return PlatformBiometricKeyStore(
    title: appName,
    subtitle: l.biometricsPrompt,
    cancel: l.commonCancel,
  );
});
final httpProvider = Provider<Dio>((ref) => createDio());
final demoLedgerProvider = Provider<DemoLedger>(
  (ref) => DemoLedger(ref.watch(kvStoreProvider)),
);
final biometricGateProvider = Provider<BiometricGate>((ref) => LocalAuthGate());
final secureScreenProvider = Provider<SecureScreen>(
  (ref) => const SecureScreen(),
);

/// Testnet chains or the demo ledger, following the app mode.
final walletBackendProvider = Provider<WalletBackend>((ref) {
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  if (mode == AppMode.demo) return DemoBackend(ref.watch(demoLedgerProvider));
  final dio = ref.watch(httpProvider);
  return TestnetBackend(
    eth: EthClient(dio),
    tron: TronClient(dio),
    btc: BtcClient(dio),
  );
});

/// One client for the whole app session, so the in-memory access token survives mode changes.
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: checkedApiUrl(apiBaseUrl, release: kReleaseMode),
    store: ref.watch(secureStoreProvider),
    mode: () => ref.read(settingsProvider).mode,
  ),
);

class AppSettings {
  const AppSettings({
    this.mode = defaultMode,
    this.fiat = Fiat.usd,
    this.locale,
    this.autoLockSeconds = SecurityConfig.defaultAutoLockSeconds,
    this.hideBalances = false,
    this.onboardingSeen = false,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    var mode = AppMode.parse(j['mode'] as String?) ?? defaultMode;
    if (mode == AppMode.production && !productionReady) mode = defaultMode;
    final lock = (j['autoLock'] as num?)?.toInt();
    return AppSettings(
      mode: mode,
      fiat: Fiat.parse(j['fiat'] as String?),
      locale: j['locale'] as String?,
      autoLockSeconds: SecurityConfig.autoLockOptions.contains(lock)
          ? lock!
          : SecurityConfig.defaultAutoLockSeconds,
      hideBalances: j['hideBalances'] == true,
      onboardingSeen: j['onboardingSeen'] == true,
    );
  }

  final AppMode mode;
  final Fiat fiat;

  /// Language code, or null for the system language.
  final String? locale;
  final int autoLockSeconds;
  final bool hideBalances;
  final bool onboardingSeen;

  AppSettings copyWith({
    AppMode? mode,
    Fiat? fiat,
    String? Function()? locale,
    int? autoLockSeconds,
    bool? hideBalances,
    bool? onboardingSeen,
  }) => AppSettings(
    mode: mode ?? this.mode,
    fiat: fiat ?? this.fiat,
    locale: locale == null ? this.locale : locale(),
    autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
    hideBalances: hideBalances ?? this.hideBalances,
    onboardingSeen: onboardingSeen ?? this.onboardingSeen,
  );

  Map<String, Object?> toJson() => {
    'mode': mode.wire,
    'fiat': fiat.code,
    'locale': locale,
    'autoLock': autoLockSeconds,
    'hideBalances': hideBalances,
    'onboardingSeen': onboardingSeen,
  };
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const storageKey = 'monvex.settings.v1';

  @override
  AppSettings build() {
    final raw = ref.watch(kvStoreProvider).getString(storageKey);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> update(AppSettings Function(AppSettings) change) async {
    state = change(state);
    await ref
        .read(kvStoreProvider)
        .setString(storageKey, jsonEncode(state.toJson()));
  }

  /// PRODUCTION cannot be selected while [productionReady] is false.
  Future<void> setMode(AppMode mode) async {
    if (mode == AppMode.production && !productionReady) {
      throw StateError('PRODUCTION is disabled');
    }
    await update((s) => s.copyWith(mode: mode));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
