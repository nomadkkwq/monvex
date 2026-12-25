import 'package:blockchain_utils/blockchain_utils.dart';

import '../../config/assets.dart';
import 'hd_wallet.dart';

enum AddressError { empty, format, checksum, network }

sealed class AddressCheck {
  const AddressCheck();
}

class AddressOk extends AddressCheck {
  const AddressOk(this.address);

  /// Canonical form: EIP-55 for Ethereum, lower case for bech32.
  final String address;
}

class AddressInvalid extends AddressCheck {
  const AddressInvalid(this.error);
  final AddressError error;
}

final _ethRe = RegExp(r'^0x[0-9a-fA-F]{40}$');
final _tronRe = RegExp(r'^T[1-9A-HJ-NP-Za-km-z]{33}$');

AddressCheck checkEthAddress(String input) {
  final a = input.trim();
  if (a.isEmpty) return const AddressInvalid(AddressError.empty);
  if (!_ethRe.hasMatch(a)) {
    return _tronRe.hasMatch(a)
        ? const AddressInvalid(AddressError.network)
        : const AddressInvalid(AddressError.format);
  }
  final body = a.substring(2);
  final mixed = body != body.toLowerCase() && body != body.toUpperCase();
  final checksummed = toChecksumAddress(a);
  if (mixed && checksummed != a) {
    return const AddressInvalid(AddressError.checksum);
  }
  return AddressOk(checksummed);
}

AddressCheck checkTronAddress(String input) {
  final a = input.trim();
  if (a.isEmpty) return const AddressInvalid(AddressError.empty);
  if (!_tronRe.hasMatch(a)) {
    return _ethRe.hasMatch(a)
        ? const AddressInvalid(AddressError.network)
        : const AddressInvalid(AddressError.format);
  }
  final List<int> bytes;
  try {
    bytes = Base58Decoder.decodeWithChecksum(a);
  } catch (_) {
    return const AddressInvalid(AddressError.checksum);
  }
  if (bytes.length != 21 || bytes[0] != 0x41) {
    return const AddressInvalid(AddressError.format);
  }
  return AddressOk(a);
}

/// Testnet bech32 (tb1q…) and bech32m (tb1p…) only. Mainnet addresses are a network error.
AddressCheck checkBtcTestnetAddress(String input) {
  final a = input.trim();
  if (a.isEmpty) return const AddressInvalid(AddressError.empty);
  final lower = a.toLowerCase();
  if (lower.startsWith('bc1') || RegExp(r'^[13]').hasMatch(a)) {
    return const AddressInvalid(AddressError.network);
  }
  if (!lower.startsWith('tb1')) {
    return const AddressInvalid(AddressError.format);
  }
  if (a != lower && a != a.toUpperCase()) {
    return const AddressInvalid(AddressError.format);
  }
  try {
    SegwitBech32Decoder.decode('tb', lower);
  } catch (_) {
    return const AddressInvalid(AddressError.checksum);
  }
  return AddressOk(lower);
}

AddressCheck checkAddress(Chain chain, String input) => switch (chain) {
  Chain.eth => checkEthAddress(input),
  Chain.tron => checkTronAddress(input),
  Chain.btc => checkBtcTestnetAddress(input),
};

bool sameAddress(Chain chain, String a, String b) => chain == Chain.tron
    ? a.trim() == b.trim()
    : a.trim().toLowerCase() == b.trim().toLowerCase();

String _significant(Chain chain, String a) {
  final t = a.trim();
  return switch (chain) {
    Chain.eth => t.substring(2).toLowerCase(),
    Chain.tron => t.substring(1),
    Chain.btc => t.toLowerCase().replaceFirst('tb1', ''),
  };
}

/// Address-poisoning check: same first and last four characters, different address.
bool isLookalike(Chain chain, String candidate, String known) {
  if (sameAddress(chain, candidate, known)) return false;
  final a = _significant(chain, candidate);
  final b = _significant(chain, known);
  if (a.length < 8 || b.length < 8) return false;
  return a.substring(0, 4) == b.substring(0, 4) &&
      a.substring(a.length - 4) == b.substring(b.length - 4);
}

String? findLookalike(Chain chain, String candidate, Iterable<String> known) {
  for (final k in known) {
    if (isLookalike(chain, candidate, k)) return k;
  }
  return null;
}
