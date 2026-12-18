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
      case 5:
        pos += 4;
      default:
        throw const ChainException('TX_DECODE');
    }
    if (pos > buf.length) throw const ChainException('TX_DECODE');
  }
  return fields;
}

Iterable<_Field> _all(List<_Field> fields, int no) =>
    fields.where((f) => f.no == no);
_Field? _first(List<_Field> fields, int no) => _all(fields, no).firstOrNull;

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

  final top = _decodeProto(raw);
  final contracts = _all(top, 11).toList();
  if (contracts.length != 1 || contracts.first.bytes == null) {
    throw const ChainException('TX_UNEXPECTED');
  }

  final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final expiration = _first(top, 8)?.varint;
  if (expiration == null ||
      expiration.toInt() < nowMs - 60000 ||
      expiration.toInt() > nowMs + TronConfig.txExpirationMax.inMilliseconds) {
    throw const ChainException('TX_EXPIRATION');
  }

  final contract = _decodeProto(contracts.first.bytes!);
  final type = _first(contract, 1)?.varint?.toInt() ?? -1;
  final any = _first(contract, 2)?.bytes;
  if (any == null) throw const ChainException('TX_UNEXPECTED');
  final value = _first(_decodeProto(any), 2)?.bytes;
  if (value == null) throw const ChainException('TX_UNEXPECTED');
  final params = _decodeProto(value);
  Uint8List bytesOf(int no) => _first(params, no)?.bytes ?? Uint8List(0);
  BigInt intOf(int no) => _first(params, no)?.varint ?? BigInt.zero;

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
      final feeLimit = _first(top, 18)?.varint ?? BigInt.zero;
      if (feeLimit > TronConfig.feeLimitSun) {
        throw const ChainException('TX_FEE_LIMIT');
      }
  }
}

/// Signature for `/wallet/broadcasttransaction`.
String signTronTxId(String txId, Uint8List privateKey) =>
    signDigestRecoverable(privateKey, hexToBytes(txId));
