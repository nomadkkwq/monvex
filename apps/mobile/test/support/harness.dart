// Shared widget-test harness: the real app with in-memory storage, no network, no biometrics.
import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monvex/app/app.dart';
import 'package:monvex/app/router.dart';
import 'package:monvex/core/api/api_client.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/security/secure_store.dart';
import 'package:monvex/core/security/vault.dart';
import 'package:monvex/core/storage/kv_store.dart';
import 'package:monvex/l10n/app_localizations.dart';
import 'package:monvex/platform/device_security.dart';
import 'package:monvex/state/core_providers.dart';
import 'package:monvex/ui/pin_pad.dart';

const phrase =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';
const ethAddress = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const tronAddress = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const otherTron = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';
const pin = '135790';

final l = lookupAppLocalizations(const Locale('en'));

class NoBiometrics implements BiometricGate {
  @override
  Future<BiometricKind> available() async => BiometricKind.none;

  @override
  Future<bool> confirmEnrolment(String reason) async => false;
}

/// No network in widget tests: every request fails like an offline phone.
class Offline implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async => throw DioException.connectionError(
    requestOptions: o,
    reason: 'offline in tests',
  );

  @override
  void close({bool force = false}) {}
}

/// Answers by path; anything else is 404.
class FakeApi implements HttpClientAdapter {
  FakeApi(this.routes);
  final Map<String, Object? Function(RequestOptions)> routes;
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    requests.add(
      '${o.method} ${o.uri.path}${o.uri.query.isEmpty ? '' : '?'}${o.uri.query}',
    );
    for (final e in routes.entries) {
      if (o.uri.path.endsWith(e.key) || o.uri.path.contains('${e.key}/')) {
        return ResponseBody.fromString(
          jsonEncode(e.value(o)),
          200,
          headers: {
            'content-type': ['application/json'],
          },
        );
      }
    }
    return ResponseBody.fromString('{}', 404);
  }

  @override
  void close({bool force = false}) {}
}

/// Prices with 24h changes and a chart whose last point equals the current price.
FakeApi marketApi() {
  const usd = {
    'ethereum': (3000.0, 2.0),
    'tron': (0.25, -4.0),
    'tether': (1.0, 0.0),
    'bitcoin': (90000.0, 1.0),
  };
  return FakeApi({
    '/market/prices': (_) => {
      'source': 'coingecko',
      'synthetic': false,
      'as_of': '2026-12-22T10:00:00Z',
      'assets': [
        for (final e in usd.entries)
          {
            'coingecko_id': e.key,
            'prices': {'usd': '${e.value.$1}'},
            'change_24h_pct': '${e.value.$2}',
          },
      ],
    },
    '/market/charts': (o) {
      final price = usd[o.uri.pathSegments.last]!.$1;
      return {
        'synthetic': false,
        'points': [
          for (var i = 0; i <= 80; i++)
            [
              1766300000000 + i * 3600000,
              '${price * (1 + 0.04 * math.sin(i / 9) * (80 - i) / 80 - 0.03 * (80 - i) / 80)}',
            ],
        ],
      };
    },
  });
}

class Harness {
  Harness({String mode = 'DEMO', String? locale, this.backend, this.api}) {
    kv.values['monvex.settings.v1'] = jsonEncode({
      'mode': mode,
      'locale': locale,
    });
  }

  /// Replaces the network or the demo ledger.
  final WalletBackend? backend;

  /// Answers MONVEX API requests. Without it the build has no API address.
  final HttpClientAdapter? api;

  final store = MemorySecureStore();
  final kv = MemoryKvStore();
  final bioKey = MemoryBiometricKeyStore();
  late final vault = Vault(store, bioKey, kdf: const KdfParams(1 << 10, 8, 1));

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          kvStoreProvider.overrideWithValue(kv),
          secureStoreProvider.overrideWithValue(store),
          vaultProvider.overrideWithValue(vault),
          biometricGateProvider.overrideWithValue(NoBiometrics()),
          if (api != null)
            apiClientProvider.overrideWith(
              (ref) => ApiClient(
                baseUrl: 'https://api.test/v1',
                store: store,
                mode: () => ref.read(settingsProvider).mode,
                dio: Dio(BaseOptions(baseUrl: 'https://api.test/v1'))
                  ..httpClientAdapter = api!,
              ),
            ),
          if (backend != null)
            walletBackendProvider.overrideWithValue(backend!),
          httpProvider.overrideWithValue(Dio()..httpClientAdapter = Offline()),
        ],
        child: const MonvexApp(),
      ),
    );
    await settle(tester);
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MonvexApp)));

  void go(WidgetTester tester, String location) =>
      container(tester).read(routerProvider).go(location);

  /// Unmounts the app so periodic timers (outbox polling, animations) are cancelled.
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }
}

/// Lets real async work (scrypt in an isolate, key derivation) finish, then advances frames.
/// pumpAndSettle cannot be used: loading skeletons animate forever.
Future<void> settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Key derivation runs in a fresh isolate, which is slow to start in debug builds: wait for the result
/// instead of for a fixed time.
Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 80 && !done(); i++) {
    await settle(tester, rounds: 1);
  }
  await settle(tester, rounds: 2);
}

Future<void> enterPin(WidgetTester tester, String value) async {
  for (final d in value.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(PinPad), matching: find.text(d)),
    );
    await tester.pump();
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await settle(tester);
}
