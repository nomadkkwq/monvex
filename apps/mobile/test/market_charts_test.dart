import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/app_mode.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/config/constants.dart';
import 'package:monvex/core/api/api_client.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/crypto/amount.dart';
import 'package:monvex/core/demo/demo_ledger.dart';
import 'package:monvex/core/market/market.dart';
import 'package:monvex/core/security/secure_store.dart';
import 'package:monvex/state/wallet_state.dart';
import 'package:monvex/ui/format.dart';
import 'package:monvex/ui/price_chart.dart';

import 'support/harness.dart';

PriceSeries _series(List<(int, double)> p, {bool synthetic = false}) =>
    PriceSeries([
      for (final (t, v) in p) (time: t, value: v),
    ], synthetic: synthetic);

/// Balances that can be switched off, like a phone losing its connection.
class _Flaky implements WalletBackend {
  bool online = true;

  @override
  Future<BigInt> balance(AssetId id, String address) async {
    if (!online) throw Exception('offline');
    return id == AssetId.trxNile ? toBaseUnits('42', 6) : BigInt.zero;
  }

  @override
  Future<List<ChainTx>> history(AssetId id, String address) async => const [];

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

void main() {
  test('chart points are sorted and broken ones dropped', () {
    final s = PriceSeries.fromApi({
      'synthetic': true,
      'points': [
        [3, '1.5'],
        [1, '1.0'],
        [2, 'n/a'],
        'x',
      ],
    });
    expect(s.points, [(time: 1, value: 1.0), (time: 3, value: 1.5)]);
    expect(s.synthetic, isTrue);
  });

  test('holdings are valued with the price known at each moment', () {
    final s = combineSeries([
      (2, _series([(0, 10), (10, 20), (20, 30)])),
      (1, _series([(5, 100), (15, 200), (25, 300)], synthetic: true)),
    ]);
    // Starts where the later series starts; the earlier price holds between points.
    expect(s.points.map((p) => (p.time, p.value)), [
      (5, 2 * 10 + 100),
      (15, 2 * 20 + 200),
      (25, 2 * 30 + 300),
    ]);
    expect(s.synthetic, isTrue);
  });

  test('a missing series gives no chart instead of a wrong one', () {
    expect(
      combineSeries([
        (1, _series([(0, 1), (1, 2)])),
        (1, _series([])),
      ]).isEmpty,
      isTrue,
    );
  });

  test('24h change is unknown when one holding has no change', () {
    AssetBalance b(AssetId id, String v) => AssetBalance(
      assetInfo(id),
      '',
      amount: toBaseUnits(v, assetInfo(id).decimals),
    );
    PriceBook book(double? tron) => PriceBook(
      rates: const {
        'tron': {'usd': 0.25},
        'tether': {'usd': 1.0},
      },
      change24h: {'tron': tron, 'tether': 0},
      asOf: DateTime(2026),
      source: 't',
      synthetic: false,
    );
    final held = [b(AssetId.trxNile, '400'), b(AssetId.usdtNile, '100')];
    final c = change24h(held, book(25), Fiat.usd)!;
    expect(c.amount, closeTo(20, 1e-9)); // 80 a day ago, 100 now
    expect(c.percent, closeTo(100 * 20 / 180, 1e-9));
    expect(change24h(held, book(null), Fiat.usd), isNull);
  });

  test('percentages follow the language and are never "-0.00"', () {
    expect(formatPercent(1.2, 'ru'), '+1,20%');
    expect(formatPercent(-4, 'en'), '−4.00%');
    expect(formatPercent(-0.001, 'en'), '0%');
  });

  testWidgets('dashboard draws the chart and keeps ranges for two minutes', (
    tester,
  ) async {
    final api = marketApi();
    final h = Harness(api: api);
    await tester.runAsync(() async {
      await h.vault.create(mnemonic: phrase, pin: pin);
      await DemoLedger(
        h.kv,
      ).ramp(TxKind.buy, AssetId.trxNile, tronAddress, toBaseUnits('100', 6));
    });
    await h.pump(tester);
    await enterPin(tester, pin);
    await settleUntil(
      tester,
      () => find.byType(PriceChart).evaluate().isNotEmpty,
    );
    expect(find.byType(PriceChart), findsOneWidget);
    expect(find.text(l.chartHoldingsNote), findsOneWidget);
    int charts() => api.requests.where((r) => r.contains('/charts/')).length;
    expect(charts(), 1, reason: 'one asset held, one request');
    await tapText(tester, l.homeRange1D);
    expect(charts(), 2);
    await tapText(tester, l.homeRange1W);
    await tapText(tester, l.homeRange1D);
    expect(charts(), 2, reason: 'both ranges are still in memory');
    await h.dispose(tester);
  });

  testWidgets('offline shows the last amounts and says so, then recovers', (
    tester,
  ) async {
    final backend = _Flaky();
    final h = Harness(mode: 'TESTNET', backend: backend);
    await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
    await h.pump(tester);
    await enterPin(tester, pin);
    await settleUntil(tester, () => find.text('42').evaluate().isNotEmpty);
    expect(find.text(l.homeOffline), findsNothing);

    backend.online = false;
    h.container(tester).invalidate(balancesProvider);
    await settle(tester);
    expect(find.text(l.homeOffline), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.byTooltip(l.homeLastKnown), findsWidgets);

    backend.online = true;
    await tapText(tester, l.commonRetry);
    expect(find.text(l.homeOffline), findsNothing);
    await h.dispose(tester);
  });

  test('reads the unread counter the way the API sends it', () async {
    final api = ApiClient(
      baseUrl: 'https://api.test/v1',
      store: MemorySecureStore(),
      mode: () => AppMode.testnet,
      dio: Dio(BaseOptions(baseUrl: 'https://api.test/v1'))
        ..httpClientAdapter = FakeApi({
          '/notifications/unread-count': (_) => {'unread': 3},
        }),
    );
    expect(await api.unreadCount(), 3);
  });
}
