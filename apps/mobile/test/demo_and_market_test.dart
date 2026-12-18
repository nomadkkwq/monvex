import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/config/constants.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/chain/wallet_backend.dart';
import 'package:monvex/core/crypto/amount.dart';
import 'package:monvex/core/demo/demo_ledger.dart';
import 'package:monvex/core/errors.dart';
import 'package:monvex/core/market/market.dart';
import 'package:monvex/core/storage/kv_store.dart';

const eth = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const eth2 = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed';
const tron = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const tron2 = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';
const btc = 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl';

BigInt units(String v, int d) => toBaseUnits(v, d);

void main() {
  group('amounts', () {
    test('exact decimal conversion', () {
      expect(toBaseUnits('1.5', 6), BigInt.from(1500000));
      expect(toBaseUnits('0,25', 6), BigInt.from(250000));
      expect(
        fromBaseUnits(BigInt.parse('1234567890000000'), 18),
        '0.00123456789',
      );
      expect(fromBaseUnits(BigInt.from(1500000), 6, maxFraction: 2), '1.5');
      expect(
        () => toBaseUnits('1.0000001', 6),
        throwsA(isA<AmountException>()),
      );
      expect(() => toBaseUnits('abc', 6), throwsA(isA<AmountException>()));
    });

    test('max sendable keeps the fee for native coins only', () {
      expect(
        maxSendable(BigInt.from(100), BigInt.from(30), native: true),
        BigInt.from(70),
      );
      expect(
        maxSendable(BigInt.from(20), BigInt.from(30), native: true),
        BigInt.zero,
      );
      expect(
        maxSendable(BigInt.from(100), BigInt.from(30), native: false),
        BigInt.from(100),
      );
    });

    test('input sanitizing', () {
      expect(
        sanitizeAmountInput('1,5', 6),
        '1.5',
        reason: 'comma is a decimal separator',
      );
      expect(sanitizeAmountInput('12.3456', 2), '12.34');
      expect(sanitizeAmountInput('12a#', 2), '12');
      expect(sanitizeAmountInput('007', 6), '7');
      expect(sanitizeAmountInput('1.2.3', 6), '1.23');
    });
  });

  group('demo market', () {
    final now = DateTime.utc(2026, 12, 18);
    final prices = demoPrices(now);

    test('demo prices are marked synthetic', () {
      expect(prices.synthetic, isTrue);
      expect(prices.price(AssetId.ethSepolia, Fiat.usd), 3000);
    });

    test('swap takes a 0.5% fee from the amount given', () {
      final q = quoteSwap(
        AssetId.usdtNile,
        AssetId.ethSepolia,
        units('300', 6),
        prices,
      );
      expect(q.fee, units('1.5', 6));
      expect(q.receive, units('0.0995', 18));
      expect(
        () => quoteSwap(AssetId.trxNile, AssetId.trxNile, BigInt.one, prices),
        throwsA(isA<QuoteException>()),
      );
    });

    test('buy quotes apply limits, fees and a 30 s expiry', () {
      final q = quoteBuy(AssetId.usdtNile, Fiat.usd, 100, prices, now);
      expect(q.providerFee, 2.5);
      expect(q.networkFee, 1.0);
      expect(q.cryptoAmount, units('96.5', 6));
      expect(q.expiresAt, now.add(const Duration(seconds: 30)));
      expect(
        () => quoteBuy(AssetId.usdtNile, Fiat.usd, 10, prices, now),
        throwsA(
          isA<QuoteException>().having(
            (e) => e.error,
            'error',
            QuoteError.belowMin,
          ),
        ),
      );
      expect(
        () => quoteBuy(AssetId.usdtNile, Fiat.usd, 5000, prices, now),
        throwsA(
          isA<QuoteException>().having(
            (e) => e.error,
            'error',
            QuoteError.aboveMax,
          ),
        ),
      );
    });

    test('sell quotes', () {
      final q = quoteSell(
        AssetId.usdtNile,
        Fiat.usd,
        units('100', 6),
        prices,
        now,
      );
      expect(q.fiatAmount, 96.5);
    });

    test('card numbers are Luhn-checked', () {
      expect(isValidCardNumber('4242 4242 4242 4242'), isTrue);
      expect(isValidCardNumber('4242 4242 4242 4241'), isFalse);
      expect(isValidCardNumber('1234'), isFalse);
    });
  });

  group('demo ledger', () {
    late MemoryKvStore kv;
    late DateTime now;
    late DemoLedger ledger;

    setUp(() {
      kv = MemoryKvStore();
      now = DateTime.utc(2026, 12, 18, 12);
      ledger = DemoLedger(kv, clock: () => now);
    });

    test('starts empty; buy credits, sell debits', () async {
      expect(ledger.balance(AssetId.usdtNile, tron), BigInt.zero);
      await ledger.ramp(TxKind.buy, AssetId.usdtNile, tron, units('50', 6));
      expect(ledger.balance(AssetId.usdtNile, tron), units('50', 6));
      await ledger.ramp(TxKind.sell, AssetId.usdtNile, tron, units('20', 6));
      expect(ledger.balance(AssetId.usdtNile, tron), units('30', 6));
      final h = ledger.history(AssetId.usdtNile, tron);
      expect(h.map((t) => t.kind), containsAll([TxKind.buy, TxKind.sell]));
      expect(h.every((t) => t.simulated), isTrue);
    });

    test(
      'send moves value and charges the fee; pending, then confirmed',
      () async {
        await ledger.ramp(TxKind.buy, AssetId.ethSepolia, eth, units('1', 18));
        final fee = ledger.estimateFee(AssetId.ethSepolia, eth2);
        final hash = await ledger.send(
          AssetId.ethSepolia,
          eth,
          eth2,
          units('0.4', 18),
          fee,
        );
        expect(ledger.balance(AssetId.ethSepolia, eth2), units('0.4', 18));
        expect(
          ledger.balance(AssetId.ethSepolia, eth),
          units('0.6', 18) - fee.fee,
        );
        expect(ledger.status(hash), TxStatus.pending);
        now = now.add(DemoLedger.confirmAfter);
        expect(ledger.status(hash), TxStatus.confirmed);
        expect(ledger.status('0xunknown'), TxStatus.failed);
      },
    );

    test('TRX to a new account pays the activation fee', () async {
      final fee = ledger.estimateFee(AssetId.trxNile, tron2);
      expect(fee.tron?.activation, isTrue);
    });

    test('swap records both legs and moves both balances', () async {
      await ledger.ramp(TxKind.buy, AssetId.usdtNile, tron, units('100', 6));
      await ledger.swap(
        (assetId: AssetId.usdtNile, address: tron, amount: units('60', 6)),
        (assetId: AssetId.trxNile, address: tron, amount: units('200', 6)),
      );
      expect(ledger.balance(AssetId.usdtNile, tron), units('40', 6));
      expect(ledger.balance(AssetId.trxNile, tron), units('200', 6));
      expect(
        ledger.history(AssetId.trxNile, tron).single.counterparty,
        swapCounterparty,
      );
    });

    test('state survives a new instance and is removed by reset', () async {
      await ledger.ramp(TxKind.buy, AssetId.trxNile, tron, units('5', 6));
      expect(
        DemoLedger(kv, clock: () => now).balance(AssetId.trxNile, tron),
        units('5', 6),
      );
      await ledger.reset();
      expect(
        DemoLedger(kv, clock: () => now).balance(AssetId.trxNile, tron),
        BigInt.zero,
      );
    });

    test('BTC cannot be sent', () {
      expect(
        () => ledger.send(
          AssetId.btcTestnet,
          btc,
          btc,
          BigInt.one,
          ledger.estimateFee(AssetId.ethSepolia, null),
        ),
        throwsA(isA<ChainException>()),
      );
    });
  });

  group('send guard', () {
    test('rejects addresses of another network', () {
      expect(
        () => assertSendable(AssetId.usdtNile, eth, demo: false),
        throwsA(isA<ChainException>()),
      );
      expect(
        () => assertSendable(AssetId.ethSepolia, tron, demo: false),
        throwsA(isA<ChainException>()),
      );
      assertSendable(AssetId.usdtNile, tron, demo: false);
      assertSendable(AssetId.ethSepolia, eth, demo: false);
    });

    test('rejects non-normalized addresses so the signed recipient is exactly the checked one', () {
      expect(
        () =>
            assertSendable(AssetId.ethSepolia, eth.toLowerCase(), demo: false),
        throwsA(isA<ChainException>()),
      );
      expect(
        () => assertSendable(AssetId.ethSepolia, ' $eth', demo: false),
        throwsA(isA<ChainException>()),
      );
    });

    test('BTC is receive-only and Sepolia USDT exists only in DEMO', () {
      expect(
        () => assertSendable(AssetId.btcTestnet, btc, demo: false),
        throwsA(isA<ChainException>()),
      );
      expect(
        () => assertSendable(AssetId.usdtSepolia, eth, demo: false),
        throwsA(isA<ChainException>()),
      );
      assertSendable(AssetId.usdtSepolia, eth, demo: true);
    });

    test('the demo backend never broadcasts and uses the same guard', () async {
      final backend = DemoBackend(DemoLedger(MemoryKvStore()));
      expect(backend.simulated, isTrue);
      expect(
        () => backend.send(
          id: AssetId.usdtNile,
          from: tron,
          to: eth,
          amount: BigInt.one,
          fee: FeeEstimate(fee: BigInt.zero, feeAsset: AssetId.usdtNile),
          privateKey: Uint8List(32),
        ),
        throwsA(isA<ChainException>()),
      );
    });
  });
}
