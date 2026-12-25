import 'package:flutter/painting.dart';

import 'app_mode.dart';

/// Chains supported by the wallet. Derivation paths live in `core/crypto/hd_wallet.dart`.
enum Chain {
  eth('ethereum-sepolia', 'Ethereum Sepolia', 'https://sepolia.etherscan.io'),
  tron('tron-nile', 'TRON Nile', 'https://nile.tronscan.org/#'),
  btc('bitcoin-testnet4', 'Bitcoin Testnet4', 'https://mempool.space/testnet4');

  const Chain(this.networkId, this.networkName, this.explorer);

  /// Network id used by the MONVEX API (`/v1/networks`).
  final String networkId;
  final String networkName;
  final String explorer;

  String explorerTx(String hash) => switch (this) {
    Chain.eth => '$explorer/tx/$hash',
    Chain.tron => '$explorer/transaction/$hash',
    Chain.btc => '$explorer/tx/$hash',
  };

  String explorerAddress(String address) => '$explorer/address/$address';
}

enum AssetId {
  usdtNile('usdt-nile'),
  usdtSepolia('usdt-sepolia'),
  ethSepolia('eth-sepolia'),
  trxNile('trx-nile'),
  btcTestnet('btc-testnet');

  const AssetId(this.code);

  /// Asset id shared with the API and the legacy app.
  final String code;

  static AssetId? parse(String? code) {
    for (final id in values) {
      if (id.code == code) return id;
    }
    return null;
  }
}

class AssetInfo {
  const AssetInfo({
    required this.id,
    required this.chain,
    required this.symbol,
    required this.name,
    required this.network,
    required this.decimals,
    required this.native,
    required this.feeAsset,
    required this.coingeckoId,
    required this.color,
    required this.canSend,
    this.standard,
    this.contract,
    this.demoOnly = false,
  });

  final AssetId id;
  final Chain chain;
  final String symbol;
  final String name;
  final String network;
  final String? standard;
  final int decimals;
  final bool native;
  final AssetId feeAsset;
  final String coingeckoId;
  final Color color;

  /// BTC is receive-only: the app has no UTXO coin selection or PSBT signing yet.
  final bool canSend;

  /// Exists only on the demo ledger (no Sepolia USDT contract is configured).
  final bool demoOnly;
  final String? contract;
}

/// USDT on TRON Nile (TRC-20). Same contract as the legacy app and the API catalog.
const tronNileUsdtContract = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';

const allAssets = <AssetInfo>[
  AssetInfo(
    id: AssetId.usdtNile,
    chain: Chain.tron,
    symbol: 'USDT',
    name: 'Tether USD',
    network: 'TRON Nile · TRC-20',
    standard: 'TRC-20',
    decimals: 6,
    native: false,
    feeAsset: AssetId.trxNile,
    coingeckoId: 'tether',
    color: Color(0xFF26A17B),
    canSend: true,
    contract: tronNileUsdtContract,
  ),
  AssetInfo(
    id: AssetId.usdtSepolia,
    chain: Chain.eth,
    symbol: 'USDT',
    name: 'Tether USD',
    network: 'Ethereum Sepolia · ERC-20',
    standard: 'ERC-20',
    decimals: 6,
    native: false,
    feeAsset: AssetId.ethSepolia,
    coingeckoId: 'tether',
    color: Color(0xFF26A17B),
    canSend: true,
    demoOnly: true,
  ),
  AssetInfo(
    id: AssetId.ethSepolia,
    chain: Chain.eth,
    symbol: 'ETH',
    name: 'Ethereum',
    network: 'Ethereum Sepolia',
    decimals: 18,
    native: true,
    feeAsset: AssetId.ethSepolia,
    coingeckoId: 'ethereum',
    color: Color(0xFF627EEA),
    canSend: true,
  ),
  AssetInfo(
    id: AssetId.trxNile,
    chain: Chain.tron,
    symbol: 'TRX',
    name: 'TRON',
    network: 'TRON Nile',
    decimals: 6,
    native: true,
    feeAsset: AssetId.trxNile,
    coingeckoId: 'tron',
    color: Color(0xFFEB0029),
    canSend: true,
  ),
  AssetInfo(
    id: AssetId.btcTestnet,
    chain: Chain.btc,
    symbol: 'BTC',
    name: 'Bitcoin',
    network: 'Bitcoin Testnet4',
    decimals: 8,
    native: true,
    feeAsset: AssetId.btcTestnet,
    coingeckoId: 'bitcoin',
    color: Color(0xFFF7931A),
    canSend: false,
  ),
];

AssetInfo assetInfo(AssetId id) => allAssets.firstWhere((a) => a.id == id);

List<AssetInfo> assetsForMode(AppMode mode) =>
    allAssets.where((a) => !a.demoOnly || mode == AppMode.demo).toList();
