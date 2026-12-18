// Shared widget-test harness: the real app with in-memory storage, no network, no biometrics.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monvex/app/app.dart';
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
  Future<bool> authenticate(String reason) async => false;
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

class Harness {
  Harness({String mode = 'DEMO', String? locale}) {
    kv.values['monvex.settings.v1'] = jsonEncode({
      'mode': mode,
      'locale': locale,
    });
  }

  final store = MemorySecureStore();
  final kv = MemoryKvStore();
  late final vault = Vault(store, kdf: const KdfParams(1 << 10, 8, 1));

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
          httpProvider.overrideWithValue(Dio()..httpClientAdapter = Offline()),
        ],
        child: const MonvexApp(),
      ),
    );
    await settle(tester);
  }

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
