// A transfer that was sent is never lost, never called failed too early, and never sent twice by
// accident. Also covers the automatic lock and the API address check.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monvex/config/app_mode.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/config/constants.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/errors.dart';
import 'package:monvex/core/storage/kv_store.dart';
import 'package:monvex/state/activity_state.dart';
import 'package:monvex/state/core_providers.dart';
import 'package:monvex/state/wallet_state.dart';

import 'support/harness.dart';

class FakeChain implements WalletBackend {
  TxStatus next = TxStatus.pending;
  bool known = false;
  Completer<void>? gate;
  Completer<void>? feeGate;
  Object? sendError;
  int sends = 0;
  int statusCalls = 0;

  @override
  bool get simulated => false;
  @override
  Future<BigInt> balance(AssetId id, String address) async =>
      BigInt.from(50000000);
  @override
  Future<List<ChainTx>> history(AssetId id, String address) async => const [];
  @override
  Future<FeeEstimate> estimateFee(
    AssetId id,
    String from,
    String? to,
    BigInt amount,
  ) async {
    await feeGate?.future;
    return FeeEstimate(fee: BigInt.from(1000), feeAsset: AssetId.trxNile);
  }

  @override
  Future<String> send({
    required AssetId id,
    required String from,
    required String to,
    required BigInt amount,
    required FeeEstimate fee,
    required Uint8List privateKey,
  }) async {
    sends++;
    await gate?.future;
    if (sendError != null) throw sendError!;
    return 'a' * 64;
  }

  @override
  Future<TxStatus> status(AssetId id, String hash) async {
    statusCalls++;
    await gate?.future;
    return next;
  }

  @override
  Future<bool> seen(AssetId id, String hash) async => known;
}

OutboxEntry entry(
  String hash, {
  bool uncertain = false,
  Duration age = Duration.zero,
}) => OutboxEntry(
  hash: hash,
  assetId: AssetId.trxNile,
  mode: AppMode.testnet,
  kind: TxKind.transfer,
  from: tronAddress,
  to: otherTron,
  amount: BigInt.from(1000000),
  createdAt: DateTime.now().subtract(age),
  status: TxStatus.pending,
  idempotencyKey: hash,
  uncertain: uncertain,
);

void main() {
  group('sent transfers', () {
    late FakeChain chain;
    late ProviderContainer c;
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      chain = FakeChain();
      c = ProviderContainer(
        overrides: [
          kvStoreProvider.overrideWithValue(MemoryKvStore()),
          walletBackendProvider.overrideWithValue(chain),
        ],
      );
      addTearDown(c.dispose);
    });

    test('one added while statuses are being checked is kept', () async {
      final outbox = c.read(outboxProvider.notifier);
      chain.gate = Completer();
      await outbox.add(entry('first')); // starts a check that now waits
      await outbox.add(entry('second'));
      await outbox.markAllRead();
      chain.next = TxStatus.confirmed;
      chain.gate!.complete();
      chain.gate = null;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final list = c.read(outboxProvider);
      expect(list.map((e) => e.hash), ['second', 'first']);
      expect(list.last.status, TxStatus.confirmed);
      expect(list.last.read, isTrue);
    });

    test(
      'an unanswered broadcast stays open until the network knows it',
      () async {
        final outbox = c.read(outboxProvider.notifier);
        await outbox.add(entry('x', uncertain: true));
        await Future<void>.delayed(Duration.zero);
        await outbox.poll();
        expect(c.read(outboxProvider).single.uncertain, isTrue);
        expect(c.read(outboxProvider).single.status, TxStatus.pending);
        chain.known = true;
        await outbox.poll();
        expect(c.read(outboxProvider).single.uncertain, isFalse);
        expect(c.read(outboxProvider).single.status, TxStatus.pending);
      },
    );

    test(
      'a TRON transfer fails only after it can no longer be mined',
      () async {
        final outbox = c.read(outboxProvider.notifier);
        await outbox.add(
          entry('x', uncertain: true, age: const Duration(minutes: 20)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await outbox.poll();
        expect(c.read(outboxProvider).single.status, TxStatus.failed);
      },
    );

    test('nothing pending means no network calls', () async {
      final outbox = c.read(outboxProvider.notifier);
      chain.next = TxStatus.confirmed;
      await outbox.add(entry('x'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final calls = chain.statusCalls;
      await outbox.poll();
      expect(chain.statusCalls, calls);
    });
  });

  Future<Harness> openSend(WidgetTester tester, FakeChain chain) async {
    final h = Harness(mode: 'TESTNET', backend: chain);
    await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
    await h.pump(tester);
    await enterPin(tester, pin);
    await settle(tester);
    h.go(tester, '/send?asset=trx-nile&to=$otherTron&amount=5');
    await settle(tester, rounds: 12);
    await tapText(tester, l.commonContinue);
    await tester.tap(find.widgetWithText(FilledButton, l.confirmConfirm));
    await settle(tester);
    return h;
  }

  testWidgets('no answer: says so, saves it, and warns before another one', (
    tester,
  ) async {
    final chain = FakeChain()..sendError = BroadcastUnknown('b' * 64);
    final h = await openSend(tester, chain);
    await enterPin(tester, pin);
    await settleUntil(
      tester,
      () => find.text(l.resultUnknown).evaluate().isNotEmpty,
    );
    expect(find.text(l.resultUnknown), findsOneWidget);
    expect(find.text(l.resultRetry), findsNothing);
    final saved = h.container(tester).read(outboxProvider).single;
    expect(saved.uncertain, isTrue);

    h.go(tester, '/wallet');
    await settle(tester, rounds: 3);
    h.go(tester, '/send?asset=trx-nile&to=$otherTron&amount=5');
    await settle(tester, rounds: 12);
    await tapText(tester, l.commonContinue);
    expect(find.text(l.confirmUnresolvedCheck), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l.confirmConfirm));
    await settle(tester);
    expect(chain.sends, 1, reason: 'needs the explicit tick');
    await h.dispose(tester);
  });

  testWidgets('the fee must belong to the amount that is about to be sent', (
    tester,
  ) async {
    final chain = FakeChain();
    final h = Harness(mode: 'TESTNET', backend: chain);
    await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
    await h.pump(tester);
    await enterPin(tester, pin);
    await settle(tester);
    h.go(tester, '/send?asset=trx-nile&to=$otherTron&amount=5');
    await settle(tester, rounds: 12);
    bool enabled() =>
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, l.commonContinue),
            )
            .onPressed !=
        null;
    expect(enabled(), isTrue);
    chain.feeGate = Completer();
    await tester.enterText(find.widgetWithText(TextField, '5'), '6');
    await tester.pump();
    expect(enabled(), isFalse, reason: 'the fee was estimated for 5');
    chain.feeGate!.complete();
    await settle(tester, rounds: 12);
    expect(enabled(), isTrue);
    await h.dispose(tester);
  });

  testWidgets('a transfer is saved even if the wallet locks while sending', (
    tester,
  ) async {
    final chain = FakeChain()..gate = Completer();
    final h = await openSend(tester, chain);
    await enterPin(tester, pin);
    await settleUntil(tester, () => chain.sends == 1);
    expect(chain.sends, 1);
    final c = h.container(tester);
    c.read(sessionProvider.notifier).lock();
    await settle(tester, rounds: 3);
    chain.gate!.complete();
    await settle(tester);
    expect(c.read(outboxProvider).single.hash, 'a' * 64);
    await h.dispose(tester);
  });

  testWidgets('an open wallet locks itself when nobody touches it', (
    tester,
  ) async {
    final h = Harness();
    await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
    await h.pump(tester);
    await enterPin(tester, pin);
    await settle(tester);
    final c = h.container(tester);
    SessionPhase phase() => c.read(sessionProvider).phase;
    expect(phase(), SessionPhase.unlocked);
    await tester.pump(const Duration(seconds: 50));
    await tester.tapAt(const Offset(5, 300));
    await tester.pump(const Duration(seconds: 50));
    expect(phase(), SessionPhase.unlocked, reason: 'the touch restarts it');
    await tester.pump(const Duration(seconds: 11));
    expect(phase(), SessionPhase.locked);
    await h.dispose(tester);
  });

  test('a release build refuses an API address without HTTPS', () {
    const http = 'http://10.0.2.2:8000/v1';
    expect(checkedApiUrl(http, release: false), http);
    expect(checkedApiUrl(http, release: true), '');
    expect(checkedApiUrl('https://a.example/v1', release: true), isNotEmpty);
    expect(checkedApiUrl('', release: true), '');
    expect(checkedApiUrl('file:///etc', release: false), '');
  });
}
