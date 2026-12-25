import 'dart:convert';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';

import '../../config/constants.dart';
import '../errors.dart';
import 'bytes.dart';
import 'eth_signer.dart';

/// TRON nodes build unsigned transactions for us (`/wallet/createtransaction`,
/// `/wallet/triggersmartcontract`). A malicious or broken node could return a transaction that pays
/// someone else, so before signing we decode `raw_data_hex` ourselves and compare every field that
/// matters with what the user confirmed. Port of the legacy `src/core/chains/tronTx.ts`.

class _Field {
  const _Field(this.no, this.wire, {this.varint, this.bytes});
  final int no;
  final int wire;
  final BigInt? varint;
  final Uint8List? bytes;
}

(BigInt, int) _readVarint(Uint8List buf, int pos) {
  var result = BigInt.zero;
  var shift = 0;
  for (var i = 0; i < 10; i++) {
    if (pos >= buf.length) throw const ChainException('TX_DECODE');
    final b = buf[pos++];
    result |= BigInt.from(b & 0x7f) << shift;
    if (b & 0x80 == 0) return (result, pos);
    shift += 7;
  }
  throw const ChainException('TX_DECODE');
}

List<_Field> _decodeProto(Uint8List buf) {
  final fields = <_Field>[];
  var pos = 0;
  while (pos < buf.length) {
    final (key, p1) = _readVarint(buf, pos);
    pos = p1;
    final no = (key >> 3).toInt();
    final wire = (key & BigInt.from(7)).toInt();
    switch (wire) {
      case 0:
        final (v, p2) = _readVarint(buf, pos);
        pos = p2;
        fields.add(_Field(no, wire, varint: v));
      case 2:
        final (len, p2) = _readVarint(buf, pos);
        final end = p2 + len.toInt();
        if (len > BigInt.from(buf.length) || end > buf.length) {
          throw const ChainException('TX_DECODE');
        }
        fields.add(
          _Field(no, wire, bytes: Uint8List.sublistView(buf, p2, end)),
        );
        pos = end;
      case 1:
        pos += 8;
        fields.add(_Field(no, wire));
      case 5:
        pos += 4;
        fields.add(_Field(no, wire));
      default:
        throw const ChainException('TX_DECODE');
    }
    if (pos > buf.length) throw const ChainException('TX_DECODE');
  }
  return fields;
}

/// Fields of a message by number. [allowed] maps each expected field to its wire type.
///
/// Protobuf readers take the *last* of a repeated field and skip unknown ones, so a node could show
/// us the right recipient first and the network another one after it. Anything repeated or not
/// expected is refused instead.
Map<int, _Field> _strictMessage(Uint8List buf, Map<int, int> allowed) {
  final out = <int, _Field>{};
  for (final f in _decodeProto(buf)) {
    if (allowed[f.no] != f.wire || out.containsKey(f.no)) {
      throw ChainException('TX_UNEXPECTED', 'field ${f.no}');
    }
    out[f.no] = f;
  }
  return out;
}

const _varintWire = 0;
const _bytesWire = 2;

Uint8List tronAddressBytes(String address) =>
    Uint8List.fromList(Base58Decoder.decodeWithChecksum(address));

String tronAddressFromHex(String hex) =>
    Base58Encoder.encodeWithChecksum(hexToBytes(hex));

const trc20TransferSelector = 'a9059cbb';

/// ABI arguments of `transfer(address,uint256)` as hex without 0x (address without the 0x41 prefix).
String abiEncodeTransfer(String to, BigInt amount) {
  final addr = bytesToHex(tronAddressBytes(to)).substring(2).padLeft(64, '0');
  return addr + amount.toRadixString(16).padLeft(64, '0');
}

sealed class TronExpectedTx {
  const TronExpectedTx(this.owner, this.to, this.amount);
  final String owner;
  final String to;
  final BigInt amount;
}

class TrxTransferExpected extends TronExpectedTx {
  const TrxTransferExpected({
    required String owner,
    required String to,
    required BigInt amount,
  }) : super(owner, to, amount);
}

class Trc20TransferExpected extends TronExpectedTx {
  const Trc20TransferExpected({
    required String owner,
    required this.contract,
    required String to,
    required BigInt amount,
  }) : super(owner, to, amount);
  final String contract;
}

/// Throws [ChainException] unless `raw_data_hex` is exactly the expected transfer and `txID` is
/// its SHA-256.
void verifyUnsignedTronTx(
  String txId,
  String rawHex,
  TronExpectedTx expected, {
  DateTime? now,
}) {
  final raw = hexToBytes(rawHex);
  final id = hexToBytes(txId);
  if (!constantTimeEquals(QuickCrypto.sha256Hash(raw), id)) {
    throw const ChainException('TX_HASH_MISMATCH');
  }

  final isCall = expected is Trc20TransferExpected;
  // No memo (10), extra signers (9) or scripts (12); a fee limit only belongs to contract calls.
  final top = _strictMessage(raw, {
    1: _bytesWire, // ref_block_bytes
    3: _varintWire, // ref_block_num
    4: _bytesWire, // ref_block_hash
    8: _varintWire, // expiration
    11: _bytesWire, // contract
    14: _varintWire, // timestamp
    if (isCall) 18: _varintWire, // fee_limit
  });
  final contractBytes = top[11]?.bytes;
  if (contractBytes == null) throw const ChainException('TX_UNEXPECTED');

  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final expiration = top[8]?.varint;
  if (expiration == null ||
      expiration.toInt() < nowMs - 60000 ||
      expiration.toInt() > nowMs + TronConfig.txExpirationMax.inMilliseconds) {
    throw const ChainException('TX_EXPIRATION');
  }

  final contract = _strictMessage(contractBytes, const {
    1: _varintWire, // type
    2: _bytesWire, // parameter
  });
  final type = contract[1]?.varint?.toInt() ?? -1;
  final anyBytes = contract[2]?.bytes;
  if (anyBytes == null) throw const ChainException('TX_UNEXPECTED');
  final any = _strictMessage(anyBytes, const {1: _bytesWire, 2: _bytesWire});
  final value = any[2]?.bytes;
  if (value == null) throw const ChainException('TX_UNEXPECTED');
  final params = _strictMessage(value, {
    1: _bytesWire, // owner
    2: _bytesWire, // recipient, or the called contract
    3: _varintWire, // amount, or call_value
    if (isCall) 4: _bytesWire, // data
  });
  Uint8List bytesOf(int no) => params[no]?.bytes ?? Uint8List(0);
  BigInt intOf(int no) => params[no]?.varint ?? BigInt.zero;

  if (!constantTimeEquals(bytesOf(1), tronAddressBytes(expected.owner))) {
    throw const ChainException('TX_UNEXPECTED', 'owner');
  }
  switch (expected) {
    case TrxTransferExpected():
      if (type != 1) throw const ChainException('TX_UNEXPECTED', 'type');
      if (!constantTimeEquals(bytesOf(2), tronAddressBytes(expected.to))) {
        throw const ChainException('TX_UNEXPECTED', 'to');
      }
      if (intOf(3) != expected.amount) {
        throw const ChainException('TX_UNEXPECTED', 'amount');
      }
    case Trc20TransferExpected(:final contract):
      if (type != 31) throw const ChainException('TX_UNEXPECTED', 'type');
      if (!constantTimeEquals(bytesOf(2), tronAddressBytes(contract))) {
        throw const ChainException('TX_UNEXPECTED', 'contract');
      }
      if (intOf(3) != BigInt.zero) {
        throw const ChainException('TX_UNEXPECTED', 'call_value');
      }
      final data = bytesToHex(bytesOf(4));
      if (data !=
          trc20TransferSelector +
              abiEncodeTransfer(expected.to, expected.amount)) {
        throw const ChainException('TX_UNEXPECTED', 'data');
      }
      final feeLimit = top[18]?.varint ?? BigInt.zero;
      if (feeLimit > TronConfig.feeLimitSun) {
        throw const ChainException('TX_FEE_LIMIT');
      }
  }
  final url = utf8.decode(any[1]?.bytes ?? const [], allowMalformed: true);
  if (!url.endsWith(
    isCall ? '/protocol.TriggerSmartContract' : '/protocol.TransferContract',
  )) {
    throw const ChainException('TX_UNEXPECTED', 'type url');
  }
}

/// Signature for `/wallet/broadcasttransaction`.
String signTronTxId(String txId, Uint8List privateKey) =>
    signDigestRecoverable(privateKey, hexToBytes(txId));
