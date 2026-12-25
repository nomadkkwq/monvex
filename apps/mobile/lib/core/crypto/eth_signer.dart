import 'dart:convert';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';

import 'bytes.dart';
import 'rlp.dart';

Uint8List _keccak(List<int> data) =>
    Uint8List.fromList(QuickCrypto.keccak256Hash(data));

final _halfN = BigInt.parse(
  '7fffffffffffffffffffffffffffffff5d576e7357a4501ddfe92f46681b20a0',
  radix: 16,
);

class _Sig {
  const _Sig(this.r, this.s, this.recovery);
  final BigInt r;
  final BigInt s;
  final int recovery;
}

/// Deterministic (RFC 6979) secp256k1 signature over a 32-byte digest, low-s enforced.
_Sig _signDigest(Uint8List privateKey, List<int> digest) {
  final sig = Secp256k1Signer.fromBytes(privateKey).signHash(digest);
  final recovery = sig.recoveryId;
  if (recovery == null || recovery > 1) {
    throw StateError('Signature without a usable recovery id');
  }
  final s = bytesToBigInt(sig.s);
  if (s > _halfN) throw StateError('High-s signature');
  return _Sig(bytesToBigInt(sig.r), s, recovery);
}

class SignedEthTransaction {
  const SignedEthTransaction(this.raw, this.hash);
  final Uint8List raw;
  final String hash;

  String get rawHex => bytesToHex(raw, prefix: true);
}

/// EIP-1559 (type 2) transaction with an empty access list.
class Eip1559Transaction {
  Eip1559Transaction({
    required this.chainId,
    required this.nonce,
    required this.maxPriorityFeePerGas,
    required this.maxFeePerGas,
    required this.gasLimit,
    required this.to,
    required this.value,
    Uint8List? data,
  }) : data = data ?? Uint8List(0) {
    if (!RegExp(r'^0x[0-9a-fA-F]{40}$').hasMatch(to)) {
      throw ArgumentError.value(to, 'to');
    }
    if (maxPriorityFeePerGas > maxFeePerGas) {
      throw ArgumentError('maxPriorityFeePerGas > maxFeePerGas');
    }
  }

  final int chainId;
  final BigInt nonce;
  final BigInt maxPriorityFeePerGas;
  final BigInt maxFeePerGas;
  final BigInt gasLimit;
  final String to;
  final BigInt value;
  final Uint8List data;

  BigInt get maxFee => gasLimit * maxFeePerGas;

  List<Object> _fields() => [
    BigInt.from(chainId),
    nonce,
    maxPriorityFeePerGas,
    maxFeePerGas,
    gasLimit,
    hexToBytes(to),
    value,
    data,
    <Object>[],
  ];

  Uint8List signingHash() => _keccak(
    concatBytes([
      [0x02],
      rlpEncode(_fields()),
    ]),
  );

  SignedEthTransaction sign(Uint8List privateKey) {
    final sig = _signDigest(privateKey, signingHash());
    final raw = concatBytes([
      [0x02],
      rlpEncode([..._fields(), BigInt.from(sig.recovery), sig.r, sig.s]),
    ]);
    return SignedEthTransaction(raw, bytesToHex(_keccak(raw), prefix: true));
  }
}

/// EIP-191 hash of a personal message.
Uint8List hashPersonalMessage(String message) {
  final bytes = utf8.encode(message);
  return _keccak(
    concatBytes([
      utf8.encode('\x19Ethereum Signed Message:\n${bytes.length}'),
      bytes,
    ]),
  );
}

/// `personal_sign`: 65-byte r || s || v (27/28), hex with 0x. Used for address-ownership proofs.
String personalSign(Uint8List privateKey, String message) {
  final sig = _signDigest(privateKey, hashPersonalMessage(message));
  return bytesToHex(
    concatBytes([
      bigIntToBytes(sig.r, length: 32),
      bigIntToBytes(sig.s, length: 32),
      [27 + sig.recovery],
    ]),
    prefix: true,
  );
}

/// TRON signs the txID (sha256 of raw_data) directly: r || s || (recovery + 27), hex without 0x.
String signDigestRecoverable(Uint8List privateKey, List<int> digest) {
  final sig = _signDigest(privateKey, digest);
  return bytesToHex(
    concatBytes([
      bigIntToBytes(sig.r, length: 32),
      bigIntToBytes(sig.s, length: 32),
      [27 + sig.recovery],
    ]),
  );
}
