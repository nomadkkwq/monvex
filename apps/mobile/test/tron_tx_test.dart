import 'dart:convert';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/config/constants.dart';
import 'package:monvex/core/crypto/bytes.dart';
import 'package:monvex/core/crypto/tron_tx.dart';
import 'package:monvex/core/errors.dart';

// Minimal protobuf writer to build TRON raw_data the way a node does.
List<int> _varint(BigInt v) {
  final out = <int>[];
  var x = v;
  do {
    var b = (x & BigInt.from(0x7f)).toInt();
    x = x >> 7;
    if (x > BigInt.zero) b |= 0x80;
    out.add(b);
  } while (x > BigInt.zero);
  return out;
}

List<int> _intField(int no, BigInt v) => [
  ..._varint(BigInt.from(no << 3)),
  ..._varint(v),
];
List<int> _bytesField(int no, List<int> b) => [
  ..._varint(BigInt.from((no << 3) | 2)),
  ..._varint(BigInt.from(b.length)),
  ...b,
];

const owner = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const recipient = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';
const other = 'TJRabPrwbZy45sbavfcjinPJC18kjpRTv8';
final now = DateTime.utc(2026, 12, 18, 12);

({String txId, String rawHex}) build({
  required int type,
  required List<int> params,
  int contracts = 1,
  DateTime? expiration,
  BigInt? feeLimit,
  List<int> extraContract = const [],
  List<int> extraRaw = const [],
  String? url,
}) {
  final typeUrl = url != null
      ? 'type.googleapis.com/protocol.$url'
      : type == 1
      ? 'type.googleapis.com/protocol.TransferContract'
      : 'type.googleapis.com/protocol.TriggerSmartContract';
  final any = [
    ..._bytesField(1, utf8.encode(typeUrl)),
    ..._bytesField(2, params),
  ];
  final contract = [
    ..._intField(1, BigInt.from(type)),
    ..._bytesField(2, any),
    ...extraContract,
  ];
  final exp = (expiration ?? now.add(const Duration(minutes: 1)))
      .millisecondsSinceEpoch;
  final raw = <int>[
    ..._bytesField(1, [0x12, 0x34]),
    ..._bytesField(4, List.filled(8, 7)),
    ..._intField(8, BigInt.from(exp)),
    for (var i = 0; i < contracts; i++) ..._bytesField(11, contract),
    ..._intField(14, BigInt.from(now.millisecondsSinceEpoch)),
    if (feeLimit != null) ..._intField(18, feeLimit),
    ...extraRaw,
  ];
  return (
    txId: bytesToHex(QuickCrypto.sha256Hash(raw)),
    rawHex: bytesToHex(raw),
  );
}

List<int> trxParams({
  String from = owner,
  String to = recipient,
  int amount = 1500000,
}) => [
  ..._bytesField(1, tronAddressBytes(from)),
  ..._bytesField(2, tronAddressBytes(to)),
  ..._intField(3, BigInt.from(amount)),
];

List<int> trc20Params({
  String contract = tronNileUsdtContract,
  String to = other,
  int amount = 2500000,
  int callValue = 0,
}) => [
  ..._bytesField(1, tronAddressBytes(owner)),
  ..._bytesField(2, tronAddressBytes(contract)),
  if (callValue > 0) ..._intField(3, BigInt.from(callValue)),
  ..._bytesField(
    4,
    hexToBytes(
      trc20TransferSelector + abiEncodeTransfer(to, BigInt.from(amount)),
    ),
  ),
];

Matcher throwsCode(String code) =>
    throwsA(isA<ChainException>().having((e) => e.code, 'code', code));

void main() {
  final trx = TrxTransferExpected(
    owner: owner,
    to: recipient,
    amount: BigInt.from(1500000),
  );
  final usdt = Trc20TransferExpected(
    owner: owner,
    contract: tronNileUsdtContract,
    to: other,
    amount: BigInt.from(2500000),
  );

  test(
    'abiEncodeTransfer pads address (without 0x41) and amount to 32 bytes',
    () {
      final enc = abiEncodeTransfer(owner, BigInt.from(255));
      expect(enc, hasLength(128));
      expect(
        enc.substring(24, 64),
        bytesToHex(tronAddressBytes(owner)).substring(2),
      );
      expect(enc.substring(64), '${'0' * 62}ff');
    },
  );

  test('accepts the exact TRX transfer', () {
    final tx = build(type: 1, params: trxParams());
    expect(
      () => verifyUnsignedTronTx(tx.txId, tx.rawHex, trx, now: now),
      returnsNormally,
    );
  });

  test('rejects a txID that is not the hash of raw_data', () {
    final tx = build(type: 1, params: trxParams());
    final bad =
        '${tx.txId.substring(0, 63)}${tx.txId.endsWith('0') ? '1' : '0'}';
    expect(
      () => verifyUnsignedTronTx(bad, tx.rawHex, trx, now: now),
      throwsCode('TX_HASH_MISMATCH'),
    );
  });

  test('rejects a node that swaps the recipient, amount or owner', () {
    for (final params in [
      trxParams(to: other),
      trxParams(amount: 1500001),
      trxParams(from: other),
    ]) {
      final tx = build(type: 1, params: params);
      expect(
        () => verifyUnsignedTronTx(tx.txId, tx.rawHex, trx, now: now),
        throwsCode('TX_UNEXPECTED'),
      );
    }
  });

  test(
    'rejects a different contract type, two contracts, and bad expiration',
    () {
      final asCall = build(type: 31, params: trxParams());
      expect(
        () => verifyUnsignedTronTx(asCall.txId, asCall.rawHex, trx, now: now),
        throwsCode('TX_UNEXPECTED'),
      );
      final twice = build(type: 1, params: trxParams(), contracts: 2);
      expect(
        () => verifyUnsignedTronTx(twice.txId, twice.rawHex, trx, now: now),
        throwsCode('TX_UNEXPECTED'),
      );
      final late = build(
        type: 1,
        params: trxParams(),
        expiration: now.add(const Duration(hours: 2)),
      );
      expect(
        () => verifyUnsignedTronTx(late.txId, late.rawHex, trx, now: now),
        throwsCode('TX_EXPIRATION'),
      );
      final old = build(
        type: 1,
        params: trxParams(),
        expiration: now.subtract(const Duration(minutes: 5)),
      );
      expect(
        () => verifyUnsignedTronTx(old.txId, old.rawHex, trx, now: now),
        throwsCode('TX_EXPIRATION'),
      );
    },
  );

  test(
    'rejects repeated fields: the network uses the last value, not the first',
    () {
      for (final extra in [
        _bytesField(1, tronAddressBytes(other)),
        _bytesField(2, tronAddressBytes(other)),
        _intField(3, BigInt.from(999000000)),
      ]) {
        final tx = build(type: 1, params: [...trxParams(), ...extra]);
        expect(
          () => verifyUnsignedTronTx(tx.txId, tx.rawHex, trx, now: now),
          throwsCode('TX_UNEXPECTED'),
        );
      }
      final call = build(
        type: 31,
        params: [
          ...trc20Params(),
          ..._bytesField(
            4,
            hexToBytes(
              trc20TransferSelector +
                  abiEncodeTransfer(recipient, BigInt.from(2500000)),
            ),
          ),
        ],
        feeLimit: BigInt.one,
      );
      expect(
        () => verifyUnsignedTronTx(call.txId, call.rawHex, usdt, now: now),
        throwsCode('TX_UNEXPECTED'),
      );
    },
  );

  test('rejects anything the user was not shown', () {
    final trxCases = [
      // A memo costs an extra fee, and a permission changes who signs.
      build(
        type: 1,
        params: trxParams(),
        extraRaw: _bytesField(10, utf8.encode('memo')),
      ),
      build(
        type: 1,
        params: trxParams(),
        extraContract: _intField(5, BigInt.two),
      ),
      build(type: 1, params: trxParams(), extraRaw: _intField(18, BigInt.two)),
      build(type: 1, params: trxParams(), url: 'TransferAssetContract'),
      build(
        type: 1,
        params: [...trxParams(), 0x25, 0, 0, 0, 0], // field 4, fixed32
      ),
    ];
    for (final tx in trxCases) {
      expect(
        () => verifyUnsignedTronTx(tx.txId, tx.rawHex, trx, now: now),
        throwsCode('TX_UNEXPECTED'),
      );
    }
    // A TRC-10 token sent along with the USDT call.
    final token = build(
      type: 31,
      params: [
        ...trc20Params(),
        ..._intField(5, BigInt.from(1000)),
        ..._intField(6, BigInt.from(1000001)),
      ],
      feeLimit: BigInt.one,
    );
    expect(
      () => verifyUnsignedTronTx(token.txId, token.rawHex, usdt, now: now),
      throwsCode('TX_UNEXPECTED'),
    );
  });

  test('accepts the exact TRC-20 transfer within the fee limit', () {
    final tx = build(
      type: 31,
      params: trc20Params(),
      feeLimit: TronConfig.feeLimitSun,
    );
    expect(
      () => verifyUnsignedTronTx(tx.txId, tx.rawHex, usdt, now: now),
      returnsNormally,
    );
  });

  test('rejects TRC-20 changes: contract, recipient, amount, call value, fee limit', () {
    final cases = {
      'TX_UNEXPECTED': [
        build(
          type: 31,
          params: trc20Params(contract: other),
          feeLimit: BigInt.one,
        ),
        build(
          type: 31,
          params: trc20Params(to: recipient),
          feeLimit: BigInt.one,
        ),
        build(type: 31, params: trc20Params(amount: 1), feeLimit: BigInt.one),
        build(
          type: 31,
          params: trc20Params(callValue: 5),
          feeLimit: BigInt.one,
        ),
      ],
      'TX_FEE_LIMIT': [
        build(
          type: 31,
          params: trc20Params(),
          feeLimit: TronConfig.feeLimitSun + BigInt.one,
        ),
      ],
    };
    cases.forEach((code, txs) {
      for (final tx in txs) {
        expect(
          () => verifyUnsignedTronTx(tx.txId, tx.rawHex, usdt, now: now),
          throwsCode(code),
        );
      }
    });
  });

  test('rejects truncated or garbage protobuf', () {
    final tx = build(type: 1, params: trxParams());
    final cut = tx.rawHex.substring(0, tx.rawHex.length - 10);
    final cutId = bytesToHex(QuickCrypto.sha256Hash(hexToBytes(cut)));
    expect(
      () => verifyUnsignedTronTx(cutId, cut, trx, now: now),
      throwsA(isA<ChainException>()),
    );
    final junk = Uint8List.fromList([0xff, 0xff, 0xff]);
    expect(
      () => verifyUnsignedTronTx(
        bytesToHex(QuickCrypto.sha256Hash(junk)),
        bytesToHex(junk),
        trx,
        now: now,
      ),
      throwsCode('TX_DECODE'),
    );
  });
}
