// Measures work that affects smoothness. Not part of `flutter test` (which runs test/ only).
// Run: flutter test benchmark/wallet_bench_test.dart
// Debug-mode numbers on a desktop VM: compare before/after on the same machine, not with a phone.
// ignore_for_file: avoid_print
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/crypto/hd_wallet.dart';
import 'package:monvex/features/history/history_screens.dart';
import 'package:monvex/state/activity_state.dart';
import 'package:monvex/state/core_providers.dart';
import 'package:monvex/state/wallet_state.dart';
import 'package:monvex/ui/theme.dart';
import 'package:monvex/l10n/app_localizations.dart';

import '../test/support/harness.dart';

class CountingBackend implements WalletBackend {
  int historyCalls = 0;
  @override
  bool get simulated => false;
  @override
  Future<BigInt> balance(AssetId id, String address) async => BigInt.one;
  @override
  Future<List<ChainTx>> history(AssetId id, String address) async {
    historyCalls++;
    return [
      for (var i = 0; i < 50; i++)
        ChainTx(
          hash: '${id.code}-$i',
          assetId: id,
          direction: TxDirection.outgoing,
          amount: BigInt.from(1000000 + i),
          counterparty: otherTron,
          timestamp: DateTime(2026, 12, 1).subtract(Duration(hours: i * 7)),
          status: TxStatus.confirmed,
        ),
    ];
  }

  @override
  Future<FeeEstimate> estimateFee(AssetId a, String f, String? t, BigInt v) =>
      throw UnimplementedError();
  @override
  Future<String> send({
    required AssetId id,
    required String from,
    required String to,
    required BigInt amount,
    required FeeEstimate fee,
    required Uint8List privateKey,
  }) => throw UnimplementedError();
  @override
  Future<TxStatus> status(AssetId id, String hash) async => TxStatus.pending;
  @override
  Future<bool> seen(AssetId id, String hash) async => true;
}

void main() {
  test('key derivation cost', () {
    HdWallet.fromMnemonic(phrase).dispose();
    final sw = Stopwatch()..start();
    for (var i = 0; i < 5; i++) {
      final w = HdWallet.fromMnemonic(phrase);
      w.privateKey(Chain.eth);
      w.dispose();
    }
    print('BENCH derive_ms=${sw.elapsedMilliseconds / 5}');
  });

  testWidgets('history list and refetches', (tester) async {
    final h = Harness(mode: 'TESTNET');
    final backend = CountingBackend();
    final container = ProviderContainer(
      overrides: [
        kvStoreProvider.overrideWithValue(h.kv),
        secureStoreProvider.overrideWithValue(h.store),
        vaultProvider.overrideWithValue(h.vault),
        walletBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);
    final wallet = HdWallet.fromMnemonic(phrase);
    container.read(sessionProvider);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    container.read(sessionProvider.notifier).walletReady(wallet.addresses());
    final sw = Stopwatch()..start();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HistoryScreen(),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final rows = find.byType(TxTile, skipOffstage: false).evaluate().length;
    print(
      'BENCH history_first_build_ms=${sw.elapsedMilliseconds} tiles_built=$rows',
    );
    final before = backend.historyCalls;
    await container.read(outboxProvider.notifier).markAllRead();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    print(
      'BENCH history_requests_first=$before after_mark_read=${backend.historyCalls - before}',
    );
    await tester.pumpWidget(const SizedBox());
  });
}
