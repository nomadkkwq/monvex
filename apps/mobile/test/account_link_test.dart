// The account is optional, but what it is told must be complete: a paid request is reported even
// without an account, and a start without a connection does not sign anybody out.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/app_mode.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/api/api_client.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/storage/kv_store.dart';
import 'package:monvex/core/security/secure_store.dart';
import 'package:monvex/state/activity_state.dart';
import 'package:monvex/state/core_providers.dart';
import 'package:monvex/state/wallet_state.dart';

import 'support/harness.dart';

class PendingChain implements WalletBackend {
  @override
  bool get simulated => false;
  @override
  Future<TxStatus> status(AssetId id, String hash) async => TxStatus.pending;
  @override
  Future<bool> seen(AssetId id, String hash) async => false;
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

DioException refusal(RequestOptions o, int status, String code) =>
    DioException.badResponse(
      statusCode: status,
      requestOptions: o,
      response: Response(
        requestOptions: o,
        statusCode: status,
        data: {
          'error': {'code': code, 'message': '', 'retryable': false},
        },
      ),
    );

const user = {
  'id': 'u1',
  'email': 'a@example.test',
  'role': 'user',
  'locale': 'en',
  'fiat_currency': 'USD',
  'created_at': '2026-01-01T00:00:00Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer build(FakeApi api, MemorySecureStore store) {
    final c = ProviderContainer(
      overrides: [
        kvStoreProvider.overrideWithValue(MemoryKvStore()),
        secureStoreProvider.overrideWithValue(store),
        walletBackendProvider.overrideWithValue(PendingChain()),
        apiClientProvider.overrideWith(
          (ref) => ApiClient(
            baseUrl: 'https://api.test/v1',
            store: store,
            mode: () => ref.read(settingsProvider).mode,
            dio: Dio(BaseOptions(baseUrl: 'https://api.test/v1'))
              ..httpClientAdapter = api,
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  OutboxEntry payment({String? request = 'pr_1', bool uncertain = false}) =>
      OutboxEntry(
        hash: 'c' * 64,
        assetId: AssetId.trxNile,
        mode: AppMode.testnet,
        kind: TxKind.transfer,
        from: tronAddress,
        to: otherTron,
        amount: BigInt.from(5),
        createdAt: DateTime.now(),
        status: TxStatus.pending,
        idempotencyKey: 'k',
        paymentRequestId: request,
        uncertain: uncertain,
      );

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 60));

  test('a paid request is reported without an account, once', () async {
    Object? body;
    final api = FakeApi({
      '/public/payment-requests/pr_1/payments': (o) {
        body = o.data;
        return <String, Object?>{};
      },
    });
    final outbox = build(
      api,
      MemorySecureStore(),
    ).read(outboxProvider.notifier);
    await outbox.add(payment());
    await wait();
    await outbox.poll();
    expect(api.requests, ['POST /v1/public/payment-requests/pr_1/payments']);
    expect(body, {'tx_hash': 'c' * 64});
  });

  test('the report is repeated after a failure, not after a refusal', () async {
    var answer = 503;
    final api = FakeApi({'/payments': (o) => throw refusal(o, answer, 'X')});
    final c = build(api, MemorySecureStore());
    final outbox = c.read(outboxProvider.notifier);
    await outbox.add(payment());
    await wait();
    expect(c.read(outboxProvider).single.paymentSubmitted, isFalse);
    answer = 409;
    await outbox.poll();
    expect(c.read(outboxProvider).single.paymentSubmitted, isTrue);
    await outbox.poll();
    expect(api.requests, hasLength(2));
  });

  test('ordinary and unanswered transfers are not reported', () async {
    for (final e in [payment(request: null), payment(uncertain: true)]) {
      final api = FakeApi({});
      await build(
        api,
        MemorySecureStore(),
      ).read(outboxProvider.notifier).add(e);
      await wait();
      expect(api.requests, isEmpty);
    }
  });

  test('starting offline keeps the session and restores it later', () async {
    var online = false;
    final api = FakeApi({
      '/auth/refresh': (o) => online
          ? {'access_token': 'a', 'refresh_token': 'r2', 'user': user}
          : throw DioException.connectionError(
              requestOptions: o,
              reason: 'offline',
            ),
      '/me': (_) => user,
    });
    final store = MemorySecureStore();
    await store.write('monvex.api.refresh.v1', 'r1');
    final c = build(api, store);
    final sub = c.listen(accountProvider, (_, _) {});
    addTearDown(sub.close);
    await wait();
    expect(c.read(accountProvider).hasError, isTrue);
    expect(await store.read('monvex.api.refresh.v1'), 'r1');
    online = true;
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    expect(c.read(accountProvider).value?.email, 'a@example.test');
  });

  test('a rejected session is signed out and not retried', () async {
    final api = FakeApi({
      '/auth/refresh': (o) => throw refusal(o, 401, 'REFRESH_TOKEN_REUSED'),
    });
    final store = MemorySecureStore();
    await store.write('monvex.api.refresh.v1', 'r1');
    final c = build(api, store);
    expect(await c.read(accountProvider.future), isNull);
    expect(await store.read('monvex.api.refresh.v1'), isNull);
  });
}
