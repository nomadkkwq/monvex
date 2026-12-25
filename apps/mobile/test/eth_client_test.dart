import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/chain/eth_client.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/crypto/hd_wallet.dart';
import 'package:monvex/core/errors.dart';

const phrase =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';
const from = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const to = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed';

/// JSON-RPC node double. [answer] returns a result, an `{error: …}` map, or an int HTTP status.
class FakeNode implements HttpClientAdapter {
  FakeNode(this.answer);
  final Object? Function(String url, String method, List<dynamic> params)
  answer;
  final calls = <(String, String)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final req = o.data as Map<String, dynamic>;
    final method = req['method'] as String;
    calls.add((o.uri.toString(), method));
    final a = answer(o.uri.toString(), method, req['params'] as List<dynamic>);
    if (a is int) return ResponseBody.fromString('unavailable', a);
    final payload = a is Map && a.containsKey('error')
        ? {'jsonrpc': '2.0', 'id': 1, ...a}
        : {'jsonrpc': '2.0', 'id': 1, 'result': a};
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Object? sepolia(String url, String method, List<dynamic> params) =>
    switch (method) {
      'eth_chainId' => '0xaa36a7',
      'eth_getBalance' => '0xde0b6b3a7640000',
      'eth_getTransactionCount' => '0x7',
      _ => null,
    };

void main() {
  late Uint8List key;
  final fee = FeeEstimate(
    fee: BigInt.from(21000) * BigInt.from(30000000000),
    feeAsset: AssetId.ethSepolia,
    eth: EthFee(
      gasLimit: BigInt.from(21000),
      maxFeePerGas: BigInt.from(30000000000),
      maxPriorityFeePerGas: BigInt.from(1500000000),
    ),
  );

  setUpAll(() {
    final w = HdWallet.fromMnemonic(phrase);
    key = w.privateKey(Chain.eth);
    w.dispose();
  });

  EthClient client(
    FakeNode node, {
    List<String> urls = const ['https://a', 'https://b'],
  }) => EthClient(Dio()..httpClientAdapter = node, rpcUrls: urls);

  test(
    'signs locally, broadcasts and returns the hash the node confirms',
    () async {
      String? raw;
      final node = FakeNode((url, method, params) {
        if (method == 'eth_sendRawTransaction') {
          raw = params.single as String;
          return null;
        }
        return sepolia(url, method, params);
      });
      final hash = await client(node)
          .send(key, from, to, BigInt.from(1234567890000000), fee);
      expect(raw, startsWith('0x02'), reason: 'EIP-1559 typed transaction');
      expect(hash, startsWith('0x'));
      expect(node.calls.map((c) => c.$2), [
        'eth_chainId',
        'eth_getBalance',
        'eth_getTransactionCount',
        'eth_sendRawTransaction',
      ]);
    },
  );

  test('refuses to sign when the RPC is not Sepolia', () async {
    final node = FakeNode(
      (url, method, params) =>
          method == 'eth_chainId' ? '0x1' : sepolia(url, method, params),
    );
    await expectLater(
      client(node).send(key, from, to, BigInt.one, fee),
      throwsA(
        isA<ChainException>().having((e) => e.code, 'code', 'WRONG_CHAIN'),
      ),
    );
    expect(
      node.calls.map((c) => c.$2),
      isNot(contains('eth_sendRawTransaction')),
    );
  });

  test('refuses a key that does not belong to the sending address, before any request', () async {
    final node = FakeNode(sepolia);
    await expectLater(
      client(node).send(key, to, from, BigInt.one, fee),
      throwsA(
        isA<ChainException>().having((e) => e.code, 'code', 'KEY_MISMATCH'),
      ),
    );
    expect(node.calls, isEmpty);
  });

  test('checks the balance including the maximum fee', () async {
    final node = FakeNode(
      (url, method, params) =>
          method == 'eth_getBalance' ? '0x1' : sepolia(url, method, params),
    );
    await expectLater(
      client(node).send(key, from, to, BigInt.one, fee),
      throwsA(
        isA<ChainException>().having(
          (e) => e.code,
          'code',
          'INSUFFICIENT_FUNDS',
        ),
      ),
    );
  });

  test(
    'a node that returns a different hash is not believed: follow our own hash',
    () async {
      final node = FakeNode(
        (url, method, params) => method == 'eth_sendRawTransaction'
            ? '0x${'00' * 32}'
            : sepolia(url, method, params),
      );
      await expectLater(
        client(node).send(key, from, to, BigInt.one, fee),
        throwsA(
          // The node did take the transaction, so "failed" would invite a second payment.
          isA<BroadcastUnknown>().having(
            (e) => e.hash,
            'hash',
            isNot('0x${'00' * 32}'),
          ),
        ),
      );
    },
  );

  test(
    'transport errors fail over to the next RPC; node rejections do not',
    () async {
      final node = FakeNode((url, method, params) {
        if (url == 'https://a') return 503;
        if (method == 'eth_sendRawTransaction') {
          return {
            'error': {'code': -32000, 'message': 'insufficient funds for gas'},
          };
        }
        return sepolia(url, method, params);
      });
      await expectLater(
        client(node).send(key, from, to, BigInt.one, fee),
        throwsA(
          isA<ChainException>().having((e) => e.code, 'code', 'REJECTED'),
        ),
      );
      final broadcasts = node.calls
          .where((c) => c.$2 == 'eth_sendRawTransaction')
          .map((c) => c.$1)
          .toList();
      expect(broadcasts, [
        'https://a',
        'https://b',
      ], reason: 'one try per endpoint; the rejection is final');
    },
  );

  test(
    '"already known" means the same transaction is already in the pool',
    () async {
      final node = FakeNode(
        (url, method, params) => method == 'eth_sendRawTransaction'
            ? {
                'error': {'code': -32000, 'message': 'already known'},
              }
            : sepolia(url, method, params),
      );
      expect(
        await client(node).send(key, from, to, BigInt.one, fee),
        startsWith('0x'),
      );
    },
  );

  test('no answer to a broadcast is "unknown", never "failed"', () async {
    final node = FakeNode(
      (url, method, params) => method == 'eth_sendRawTransaction'
          ? 503
          : sepolia(url, method, params),
    );
    final client = EthClient(Dio()..httpClientAdapter = node);
    await expectLater(
      client.send(key, from, to, BigInt.from(1000), fee),
      throwsA(
        isA<BroadcastUnknown>().having(
          (e) => e.hash,
          'hash',
          matches(RegExp(r'^0x[0-9a-f]{64}$')),
        ),
      ),
    );
  });

  test('receipt status maps to pending, confirmed and failed', () async {
    Object? receipt;
    final c = client(FakeNode((url, method, params) => receipt));
    expect(await c.status('0x1'), TxStatus.pending);
    receipt = {'status': '0x1'};
    expect(await c.status('0x1'), TxStatus.confirmed);
    receipt = {'status': '0x0'};
    expect(await c.status('0x1'), TxStatus.failed);
  });
}
