import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/app/router.dart';
import 'package:monvex/config/app_mode.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/config/constants.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/storage/kv_store.dart';
import 'package:monvex/state/activity_state.dart';
import 'package:monvex/state/core_providers.dart';
import 'package:monvex/state/wallet_state.dart';
import 'package:monvex/ui/format.dart';

String? go(SessionPhase phase, String location) =>
    redirectFor(phase, Uri.parse(location));

void main() {
  group('route guard', () {
    test('loading shows the splash screen', () {
      expect(go(SessionPhase.loading, '/wallet'), '/splash');
      expect(go(SessionPhase.loading, '/splash'), isNull);
      expect(go(SessionPhase.storageError, '/send'), '/splash');
    });

    test('without a wallet only onboarding and setup are reachable', () {
      expect(go(SessionPhase.noWallet, '/wallet'), '/onboarding');
      expect(go(SessionPhase.noWallet, '/send?to=x'), '/onboarding');
      for (final p in [
        '/onboarding',
        '/create',
        '/create/phrase',
        '/create/verify',
        '/import',
        '/pin',
      ]) {
        expect(go(SessionPhase.noWallet, p), isNull, reason: p);
      }
    });

    test('a locked wallet goes to unlock and remembers the destination', () {
      final r = Uri.parse(go(SessionPhase.locked, '/send?asset=trx-nile')!);
      expect(r.path, '/unlock');
      expect(r.queryParameters['from'], '/send?asset=trx-nile');
      expect(go(SessionPhase.locked, '/unlock'), isNull);
      expect(go(SessionPhase.locked, '/reset'), isNull);
      expect(go(SessionPhase.locked, '/splash'), '/unlock');
      expect(
        go(SessionPhase.locked, '/create/phrase'),
        '/unlock',
        reason: 'setup screens are never restored',
      );
    });

    test(
      'after unlocking the user returns to a safe in-app destination only',
      () {
        expect(
          go(SessionPhase.unlocked, '/unlock?from=%2Fhistory'),
          '/history',
        );
        expect(go(SessionPhase.unlocked, '/unlock'), '/wallet');
        expect(
          go(SessionPhase.unlocked, '/unlock?from=https%3A%2F%2Fevil.example'),
          '/wallet',
        );
        expect(
          go(SessionPhase.unlocked, '/unlock?from=%2F%2Fevil.example'),
          '/wallet',
        );
        expect(go(SessionPhase.unlocked, '/unlock?from=%2Funlock'), '/wallet');
      },
    );

    test('an unlocked wallet skips setup screens', () {
      expect(go(SessionPhase.unlocked, '/onboarding'), '/wallet');
      expect(go(SessionPhase.unlocked, '/create/phrase'), '/wallet');
      expect(go(SessionPhase.unlocked, '/send'), isNull);
    });

    test('web pay links open the send screen with the request id', () {
      expect(
        go(SessionPhase.unlocked, '/pay?id=pr_abc123'),
        '/send?pr=pr_abc123',
      );
      expect(go(SessionPhase.unlocked, '/pay'), '/wallet');
    });
  });

  group('settings', () {
    test('PRODUCTION stored by an older build falls back to TESTNET', () {
      final s = AppSettings.fromJson({
        'mode': 'PRODUCTION',
        'autoLock': 42,
        'fiat': 'EUR',
      });
      expect(s.mode, AppMode.testnet);
      expect(s.autoLockSeconds, SecurityConfig.defaultAutoLockSeconds);
      expect(s.fiat, Fiat.eur);
    });

    test('changes persist, PRODUCTION cannot be selected', () async {
      final kv = MemoryKvStore();
      final c = ProviderContainer(
        overrides: [kvStoreProvider.overrideWithValue(kv)],
      );
      addTearDown(c.dispose);
      expect(
        c.read(settingsProvider).mode,
        AppMode.testnet,
        reason: 'default mode',
      );
      await c.read(settingsProvider.notifier).setMode(AppMode.demo);
      await c
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(locale: () => 'ru', hideBalances: true));
      expect(
        () => c.read(settingsProvider.notifier).setMode(AppMode.production),
        throwsStateError,
      );
      final stored = jsonDecode(
        kv.getString(SettingsNotifier.storageKey)!,
      ) as Map<String, dynamic>;
      expect(stored['mode'], 'DEMO');
      expect(stored['locale'], 'ru');
      expect(stored['hideBalances'], true);
    });
  });

  test('a tiny amount is not shown as zero', () {
    final eth = assetInfo(AssetId.ethSepolia);
    expect(formatCrypto(BigInt.zero, eth), '0 ETH');
    expect(formatCrypto(BigInt.from(123), eth), '<0.000001 ETH');
    expect(
      formatCrypto(BigInt.from(123), eth, maxFraction: eth.decimals),
      '0.000000000000000123 ETH',
    );
  });

  test('outbox entries survive a JSON round trip', () {
    final e = OutboxEntry(
      hash: '0xabc',
      assetId: AssetId.usdtNile,
      mode: AppMode.testnet,
      kind: TxKind.transfer,
      from: 'TFrom',
      to: 'TTo',
      amount: BigInt.parse('123456789'),
      createdAt: DateTime.fromMillisecondsSinceEpoch(1766059200000),
      status: TxStatus.pending,
      idempotencyKey: 'key-1',
      fee: BigInt.from(5),
      feeAsset: AssetId.trxNile,
      paymentRequestId: 'pr_abc123',
    );
    final back = OutboxEntry.fromJson(
      jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
    );
    expect(back.toJson(), e.toJson());
    expect(back.toChainTx().direction, TxDirection.outgoing);
    expect(back.toChainTx().simulated, isFalse);
  });

  test('dust USDT deposits are flagged as likely address poisoning', () {
    ChainTx tx(String amount, TxDirection d, AssetId id) => ChainTx(
      hash: 'h',
      assetId: id,
      direction: d,
      amount: BigInt.parse(amount),
      counterparty: 'x',
      timestamp: DateTime(2026),
      status: TxStatus.confirmed,
    );
    expect(
      isLikelySpam(tx('1000', TxDirection.incoming, AssetId.usdtNile)),
      isTrue,
    );
    expect(
      isLikelySpam(tx('100000', TxDirection.incoming, AssetId.usdtNile)),
      isFalse,
    );
    expect(
      isLikelySpam(tx('1000', TxDirection.outgoing, AssetId.usdtNile)),
      isFalse,
    );
    expect(
      isLikelySpam(tx('1000', TxDirection.incoming, AssetId.trxNile)),
      isFalse,
    );
  });
}
