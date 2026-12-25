import '../../config/assets.dart';

enum TxStatus { pending, confirmed, failed }

enum TxDirection { incoming, outgoing, self }

enum TxKind { transfer, buy, sell, swap }

class ChainTx {
  const ChainTx({
    required this.hash,
    required this.assetId,
    required this.direction,
    required this.amount,
    required this.counterparty,
    required this.timestamp,
    required this.status,
    this.fee,
    this.feeAssetId,
    this.kind = TxKind.transfer,
    this.simulated = false,
  });

  final String hash;
  final AssetId assetId;
  final TxDirection direction;
  final BigInt amount;
  final String counterparty;
  final DateTime timestamp;
  final TxStatus status;
  final BigInt? fee;
  final AssetId? feeAssetId;
  final TxKind kind;

  /// Demo ledger entry: no blockchain transaction exists.
  final bool simulated;

  ChainTx copyWith({TxStatus? status}) => ChainTx(
    hash: hash,
    assetId: assetId,
    direction: direction,
    amount: amount,
    counterparty: counterparty,
    timestamp: timestamp,
    status: status ?? this.status,
    fee: fee,
    feeAssetId: feeAssetId,
    kind: kind,
    simulated: simulated,
  );
}

class EthFee {
  const EthFee({
    required this.gasLimit,
    required this.maxFeePerGas,
    required this.maxPriorityFeePerGas,
  });
  final BigInt gasLimit;
  final BigInt maxFeePerGas;
  final BigInt maxPriorityFeePerGas;
}

class TronFee {
  const TronFee({
    required this.energy,
    required this.bandwidth,
    required this.activation,
  });
  final BigInt energy;
  final BigInt bandwidth;

  /// The recipient account does not exist yet; the network charges an activation fee.
  final bool activation;
}

/// Upper bound of what the network will charge, in [feeAsset] base units.
class FeeEstimate {
  const FeeEstimate({
    required this.fee,
    required this.feeAsset,
    this.eth,
    this.tron,
  });
  final BigInt fee;
  final AssetId feeAsset;
  final EthFee? eth;
  final TronFee? tron;
}
