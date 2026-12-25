import 'dart:isolate';
import 'dart:typed_data';

import '../../config/assets.dart';
import 'hd_wallet.dart';

/// Turning a phrase into keys takes long enough to drop frames, so it runs in a short-lived isolate.
/// The isolate's memory, including its copy of the phrase, is released when it ends.
Future<WalletAddresses> deriveAddresses(String mnemonic) => Isolate.run(() {
  final wallet = HdWallet.fromMnemonic(mnemonic);
  try {
    return wallet.addresses();
  } finally {
    wallet.dispose();
  }
});

/// The caller must wipe the returned key.
Future<Uint8List> derivePrivateKey(String mnemonic, Chain chain) =>
    Isolate.run(() {
      final wallet = HdWallet.fromMnemonic(mnemonic);
      try {
        return wallet.privateKey(chain);
      } finally {
        wallet.dispose();
      }
    });
