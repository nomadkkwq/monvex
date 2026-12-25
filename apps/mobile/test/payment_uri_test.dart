import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/payment_uri.dart';
import 'package:monvex/features/send/send_screens.dart';

const eth = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const tron = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const btc = 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl';
const btcMainnet = 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu';

PaymentRequest parsed(String raw) {
  final r = parsePayment(raw);
  expect(r, isA<PaymentParsed>(), reason: raw);
  return (r as PaymentParsed).request;
}

PaymentParseError rejected(String raw) {
  final r = parsePayment(raw);
  expect(r, isA<PaymentRejected>(), reason: raw);
  return (r as PaymentRejected).error;
}

void main() {
  group('MONVEX links', () {
    test('build and parse round trip', () {
      final link = buildPaymentLink(AssetId.usdtNile, tron, amount: '12.5');
      expect(link, startsWith('monvex:pay?'));
      final r = parsed(link);
      expect(r.chain, Chain.tron);
      expect(r.to, tron);
      expect(r.assetId, AssetId.usdtNile);
      expect(r.amount, '12.5');
    });

    test('legacy qalqan: links still parse', () {
      final r = parsed('qalqan:pay?asset=eth-sepolia&to=$eth&amount=0.01');
      expect(r.assetId, AssetId.ethSepolia);
      expect(r.to, eth);
    });

    test('an address of another network inside a link is rejected', () {
      expect(
        rejected('monvex:pay?asset=usdt-nile&to=$eth'),
        PaymentParseError.wrongNetwork,
      );
      expect(
        rejected('monvex:pay?asset=btc-testnet&to=$btcMainnet'),
        PaymentParseError.wrongNetwork,
      );
    });

    test('unknown assets and bad amounts', () {
      expect(
        rejected('monvex:pay?asset=doge&to=$tron'),
        PaymentParseError.unsupported,
      );
      expect(
        parsed('monvex:pay?asset=trx-nile&to=$tron&amount=-1').amount,
        isNull,
      );
      expect(
        parsed('monvex:pay?asset=trx-nile&to=$tron&amount=0').amount,
        isNull,
      );
    });
  });

  group('chain URIs', () {
    test('EIP-681 native transfer on Sepolia', () {
      final r = parsed('ethereum:$eth@11155111?value=1000000000000000');
      expect(r.assetId, AssetId.ethSepolia);
      expect(r.amount, '0.001');
    });

    test('EIP-681 on another chain id is rejected (stricter than legacy)', () {
      expect(
        rejected('ethereum:$eth@1?value=1'),
        PaymentParseError.wrongNetwork,
      );
    });

    test('EIP-681 function calls are rejected instead of paying the token contract', () {
      expect(
        rejected('ethereum:$eth/transfer?address=$eth&uint256=1'),
        PaymentParseError.unsupported,
      );
    });

    test('tron: and bitcoin: URIs', () {
      expect(parsed('tron:$tron?amount=5').assetId, AssetId.trxNile);
      final b = parsed('bitcoin:$btc?amount=0.0001');
      expect(b.assetId, AssetId.btcTestnet);
      expect(b.amount, '0.0001');
    });

    test('mainnet bitcoin is rejected as the wrong network', () {
      expect(rejected('bitcoin:$btcMainnet'), PaymentParseError.wrongNetwork);
      expect(rejected(btcMainnet), PaymentParseError.wrongNetwork);
    });
  });

  test('bare addresses resolve to their own chain', () {
    expect(parsed(eth).chain, Chain.eth);
    expect(
      parsed(eth.toLowerCase()).to,
      eth,
      reason: 'normalized to the checksum form',
    );
    expect(parsed(tron).chain, Chain.tron);
    expect(parsed(btc).chain, Chain.btc);
    expect(rejected('hello'), PaymentParseError.unrecognized);
    expect(rejected(''), PaymentParseError.unrecognized);
  });

  test('a bad EIP-55 checksum is not accepted', () {
    final broken = eth.replaceFirst('E', 'e');
    expect(parsePayment(broken), isA<PaymentRejected>());
  });

  group('payment request ids', () {
    test('web pay links and bare ids', () {
      expect(
        parsePaymentRequestId('https://monvex.example/pay/?id=pr_abc123'),
        'pr_abc123',
      );
      expect(parsePaymentRequestId('pr_abc123'), 'pr_abc123');
      expect(
        parsePaymentRequestId('https://monvex.example/other?id=pr_abc123'),
        isNull,
      );
      expect(
        parsePaymentRequestId('https://monvex.example/pay?id=../../x'),
        isNull,
      );
      expect(parsePaymentRequestId('javascript:pay?id=pr_abc123'), isNull);
      expect(parsePaymentRequestId(tron), isNull);
    });

    test('scan resolution and send location', () {
      expect(
        resolveScan('https://monvex.example/pay?id=pr_abc123'),
        isA<ScanToRequest>(),
      );
      final target = resolveScan('tron:$tron?amount=5');
      expect(target, isA<ScanToPayment>());
      final location = Uri.parse(
        sendLocation((target as ScanToPayment).request),
      );
      expect(location.path, '/send');
      expect(location.queryParameters, {
        'asset': 'trx-nile',
        'to': tron,
        'amount': '5',
      });
      expect(resolveScan('ethereum:$eth@1'), isA<ScanRejected>());
    });
  });
}
