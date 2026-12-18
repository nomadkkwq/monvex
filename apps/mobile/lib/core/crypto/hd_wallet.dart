import 'dart:convert';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';

import '../../config/assets.dart';
import 'bytes.dart';
import 'mnemonic.dart';

/// BIP-44/84 paths. These are the paths of the legacy app and of every wallet created with it.
/// Changing one makes existing wallets show a different (empty) address. Do not change them.
abstract final class DerivationPaths {
  static const eth = "m/44'/60'/0'/0/0";
  static const tron = "m/44'/195'/0'/0/0";
  static const btcTestnet = "m/84'/1'/0'/0/0";
  static const btcMainnet = "m/84'/0'/0'/0/0";

  static String forChain(Chain chain) => switch (chain) {
    Chain.eth => eth,
    Chain.tron => tron,
    Chain.btc => btcTestnet,
  };
}

class WalletAddresses {
  const WalletAddresses({
    required this.eth,
    required this.tron,
    required this.btc,
  });

  factory WalletAddresses.fromJson(Map<String, dynamic> json) =>
      WalletAddresses(
        eth: json['eth'] as String,
        tron: json['tron'] as String,
        btc: json['btc'] as String,
      );

  final String eth;
  final String tron;
  final String btc;

  String forChain(Chain chain) => switch (chain) {
    Chain.eth => eth,
    Chain.tron => tron,
    Chain.btc => btc,
  };

  Map<String, String> toJson() => {'eth': eth, 'tron': tron, 'btc': btc};

  String encode() => jsonEncode(toJson());
}

/// Holds a BIP-39 seed in memory for as long as keys are needed, then [dispose] zeroes it.
class HdWallet {
  HdWallet._(this._seed) : _root = Bip32Slip10Secp256k1.fromSeed(_seed);

  /// Throws [ArgumentError] for an invalid phrase. No BIP-39 passphrase, as in the legacy app.
  factory HdWallet.fromMnemonic(String mnemonic) {
    final check = checkMnemonic(mnemonic);
    if (check is! MnemonicOk) throw ArgumentError('Invalid recovery phrase');
    final secret = Bip39SeedGenerator(Mnemonic.fromList(check.words))
        .generate();
    final seed = Uint8List.fromList(secret.toBytes());
    secret.zero();
    return HdWallet._(seed);
  }

  final Uint8List _seed;
  final Bip32Slip10Secp256k1 _root;
  bool _disposed = false;

  Uint8List privateKeyAt(String path) {
    if (_disposed) throw StateError('HdWallet disposed');
    final secret = _root.derivePath(path).privateKey.toBytes();
    final key = Uint8List.fromList(secret.toBytes());
    secret.zero();
    return key;
  }

  Uint8List privateKey(Chain chain) =>
      privateKeyAt(DerivationPaths.forChain(chain));

  WalletAddresses addresses() {
    final eth = privateKey(Chain.eth);
    final tron = privateKey(Chain.tron);
    final btc = privateKey(Chain.btc);
    try {
      return WalletAddresses(
        eth: ethAddressFromKey(eth),
        tron: tronAddressFromKey(tron),
        btc: btcAddressFromKey(btc),
      );
    } finally {
      wipe(eth);
      wipe(tron);
      wipe(btc);
    }
  }

  /// Zeroes the seed copy held here. The library's internal key objects cannot be wiped from Dart.
  void dispose() {
    wipe(_seed);
    _disposed = true;
  }
}

Uint8List _uncompressedPublicKey(List<int> privateKey) => Uint8List.fromList(
  Secp256k1PrivateKey.fromBytes(privateKey).publicKey
      .toBytes(mode: CryptoKeyEncoding.uncompressed),
);

Uint8List _evmAddressBytes(List<int> privateKey) {
  final pub = _uncompressedPublicKey(privateKey);
  return Uint8List.fromList(
    QuickCrypto.keccak256Hash(pub.sublist(1)).sublist(12),
  );
}

/// EIP-55 mixed-case checksum of a 20-byte hex address.
String toChecksumAddress(String address) {
  final lower = (address.startsWith('0x') ? address.substring(2) : address)
      .toLowerCase();
  final hash = bytesToHex(QuickCrypto.keccak256Hash(ascii.encode(lower)));
  final sb = StringBuffer('0x');
  for (var i = 0; i < lower.length; i++) {
    final c = lower[i];
    sb.write(int.parse(hash[i], radix: 16) >= 8 ? c.toUpperCase() : c);
  }
  return sb.toString();
}

String ethAddressFromKey(List<int> privateKey) =>
    toChecksumAddress(bytesToHex(_evmAddressBytes(privateKey)));

String tronAddressFromKey(List<int> privateKey) =>
    Base58Encoder.encodeWithChecksum([0x41, ..._evmAddressBytes(privateKey)]);

String btcAddressFromKey(List<int> privateKey, {bool testnet = true}) {
  final compressed = Secp256k1PrivateKey.fromBytes(privateKey).publicKey
      .toBytes();
  return SegwitBech32Encoder.encode(
    testnet ? 'tb' : 'bc',
    0,
    QuickCrypto.hash160(compressed),
  );
}

String addressFromKey(Chain chain, List<int> privateKey) => switch (chain) {
  Chain.eth => ethAddressFromKey(privateKey),
  Chain.tron => tronAddressFromKey(privateKey),
  Chain.btc => btcAddressFromKey(privateKey),
};
