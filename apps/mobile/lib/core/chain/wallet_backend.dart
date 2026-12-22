import 'dart:typed_data';

import '../../config/assets.dart';
import '../crypto/address_validation.dart';
import '../demo/demo_ledger.dart';
import '../errors.dart';
import 'btc_client.dart';
import 'eth_client.dart';
import 'models.dart';
import 'tron_client.dart';

/// Balances, history, fees and sending for one app mode.
abstract interface class WalletBackend {
  /// True for the demo ledger: nothing reaches a blockchain.
  bool get simulated;

  Future<BigInt> balance(AssetId id, String address);
  Future<List<ChainTx>> history(AssetId id, String address);
  Future<FeeEstimate> estimateFee(
    AssetId id,
    String from,
    String? to,
    BigInt amount,
  );

  /// Signs on the device with [privateKey] (ignored by the demo ledger) and broadcasts.
  Future<String> send({
    required AssetId id,
    required String from,
    required String to,
    required BigInt amount,
    required FeeEstimate fee,
    required Uint8List privateKey,
  });

  Future<TxStatus> status(AssetId id, String hash);

  /// Whether the network knows a transaction whose broadcast got no answer.
  Future<bool> seen(AssetId id, String hash);
}

/// Last check before signing: the asset can be sent in this mode and the recipient is a valid
/// address of the asset's own network, so coins cannot go out on the wrong chain.
void assertSendable(AssetId id, String to, {required bool demo}) {
  final asset = assetInfo(id);
  if (!asset.canSend || (asset.demoOnly && !demo)) {
    throw const ChainException('UNSUPPORTED');
  }
  final check = checkAddress(asset.chain, to);
  if (check is! AddressOk || check.address != to) {
    throw const ChainException('BAD_ADDRESS');
  }
}

class TestnetBackend implements WalletBackend {
  TestnetBackend({required this.eth, required this.tron, required this.btc});

  final EthClient eth;
  final TronClient tron;
  final BtcClient btc;

  @override
  bool get simulated => false;

  @override
  Future<BigInt> balance(AssetId id, String address) => switch (id) {
    AssetId.ethSepolia => eth.balance(address),
    AssetId.trxNile => tron.trxBalance(address),
    AssetId.usdtNile => tron.trc20Balance(address),
    AssetId.btcTestnet => btc.balance(address),
    AssetId.usdtSepolia => throw const ChainException('UNSUPPORTED'),
  };

  @override
  Future<List<ChainTx>> history(AssetId id, String address) => switch (id) {
    AssetId.ethSepolia => eth.history(address),
    AssetId.trxNile => tron.trxHistory(address),
    AssetId.usdtNile => tron.usdtHistory(address),
    AssetId.btcTestnet => btc.history(address),
    AssetId.usdtSepolia => Future.value(const <ChainTx>[]),
  };

  @override
  Future<FeeEstimate> estimateFee(
    AssetId id,
    String from,
    String? to,
    BigInt amount,
  ) => switch (id) {
    AssetId.ethSepolia => eth.estimateFee(from, to, amount),
    AssetId.trxNile => tron.estimateTrxFee(from, to),
    AssetId.usdtNile => tron.estimateUsdtFee(from, to, amount),
    AssetId.btcTestnet ||
    AssetId.usdtSepolia => throw const ChainException('UNSUPPORTED'),
  };

  @override
  Future<String> send({
    required AssetId id,
    required String from,
    required String to,
    required BigInt amount,
    required FeeEstimate fee,
    required Uint8List privateKey,
  }) {
    assertSendable(id, to, demo: false);
    if (amount <= BigInt.zero) throw const ChainException('BAD_AMOUNT');
    return switch (id) {
      AssetId.ethSepolia => eth.send(privateKey, from, to, amount, fee),
      AssetId.trxNile => tron.sendTrx(privateKey, from, to, amount),
      AssetId.usdtNile => tron.sendUsdt(privateKey, from, to, amount),
      AssetId.btcTestnet ||
      AssetId.usdtSepolia => throw const ChainException('UNSUPPORTED'),
    };
  }

  @override
  Future<TxStatus> status(AssetId id, String hash) =>
      switch (assetInfo(id).chain) {
        Chain.eth => eth.status(hash),
        Chain.tron => tron.status(hash),
        Chain.btc => btc.status(hash),
      };

  @override
  Future<bool> seen(AssetId id, String hash) => switch (assetInfo(id).chain) {
    Chain.eth => eth.seen(hash),
    Chain.tron => tron.seen(hash),
    Chain.btc => throw const ChainException('UNSUPPORTED'),
  };
}

class DemoBackend implements WalletBackend {
  DemoBackend(this.ledger);
  final DemoLedger ledger;

  @override
  bool get simulated => true;

  @override
  Future<BigInt> balance(AssetId id, String address) async =>
      ledger.balance(id, address);

  @override
  Future<List<ChainTx>> history(AssetId id, String address) async =>
      ledger.history(id, address);

  @override
  Future<FeeEstimate> estimateFee(
    AssetId id,
    String from,
    String? to,
    BigInt amount,
  ) async => ledger.estimateFee(id, to);

  @override
  Future<String> send({
    required AssetId id,
    required String from,
    required String to,
    required BigInt amount,
    required FeeEstimate fee,
    required Uint8List privateKey,
  }) {
    assertSendable(id, to, demo: true);
    return ledger.send(id, from, to, amount, fee);
  }

  @override
  Future<TxStatus> status(AssetId id, String hash) async => ledger.status(hash);

  @override
  Future<bool> seen(AssetId id, String hash) async => true;
}
