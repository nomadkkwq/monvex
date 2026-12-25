/// Network and product constants ported from the legacy `src/config.ts`.
/// Values that change wallet behaviour (paths, limits, fees) must stay in sync with the legacy app
/// and the API until the legacy app is retired.
library;

const appName = 'MONVEX';
const appScheme = 'monvex';
const legacySchemes = ['qalqan'];

/// Base URL of the MONVEX API, e.g. `http://10.0.2.2:8000/v1` for the Android emulator.
/// Empty means "not configured": account features show NOT_CONFIGURED and prices are hidden.
const apiBaseUrl = String.fromEnvironment('MONVEX_API_URL');

/// [url] if it may be used, otherwise empty (which reads as "not configured"). A release build talks
/// to the API over HTTPS only; plain HTTP is for a development server.
String checkedApiUrl(String url, {required bool release}) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return '';
  if (uri.scheme == 'https') return url;
  return uri.scheme == 'http' && !release ? url : '';
}

class EthConfig {
  static const chainId = 11155111;
  static const rpcUrls = [
    'https://ethereum-sepolia-rpc.publicnode.com',
    'https://sepolia.drpc.org',
    'https://rpc.sepolia.org',
  ];

  /// Keyless Etherscan-compatible history API. No API keys ship in the app.
  static const historyApi = 'https://eth-sepolia.blockscout.com/api';
  static final transferGasLimit = BigInt.from(21000);
  static final defaultPriorityFee = BigInt.from(1000000000);
}

class TronConfig {
  /// Public TronGrid endpoint without an API key (keys would be extractable from the app).
  static const api = 'https://nile.trongrid.io';
  static final feeLimitSun = BigInt.from(100000000);
  static final defaultUsdtEnergy = BigInt.from(65000);
  static final newHolderUsdtEnergy = BigInt.from(130000);
  static final trxTransferBytes = BigInt.from(270);
  static final trc20TransferBytes = BigInt.from(350);
  static const txExpirationMax = Duration(minutes: 10);
}

class BtcConfig {
  /// Testnet4 only. The legacy app fell back to testnet3, which is a different chain.
  static const api = 'https://mempool.space/testnet4/api';
}

class SecurityConfig {
  static const pinLength = 6;
  static const scryptN = 1 << 14;
  static const scryptR = 8;
  static const scryptP = 1;
  static const keyLength = 32;

  /// (attempts, lock duration), most severe first.
  static const lockouts = <(int, Duration)>[
    (20, Duration(hours: 24)),
    (15, Duration(hours: 1)),
    (10, Duration(minutes: 15)),
    (5, Duration(minutes: 1)),
  ];
  static const autoLockOptions = <int>[0, 60, 300];
  static const defaultAutoLockSeconds = 60;

  /// "Lock immediately" applies to leaving the app. On screen, one minute without a touch is the least.
  static const minIdleLockSeconds = 60;
  static const resetWords = {
    'ru': 'УДАЛИТЬ',
    'en': 'DELETE',
    'zh': 'DELETE',
    'ar': 'DELETE',
  };
}

class RampConfig {
  static const minUsd = 20;
  static const maxUsd = 2000;
  static const providerFeePct = 2.5;
  static const quoteTtl = Duration(seconds: 30);
  static const demoCardLast4 = '4242';
  static const networkFeeUsd = {
    'usdt-nile': 1.0,
    'usdt-sepolia': 1.5,
    'eth-sepolia': 1.5,
    'trx-nile': 0.3,
    'btc-testnet': 2.0,
  };
}

class SwapConfig {
  static const demoFeePct = 0.5;
}

/// Incoming USDT below this amount is hidden as likely address-poisoning spam.
const usdtDustThreshold = '0.1';

class Faucet {
  const Faucet(this.label, this.url);
  final String label;
  final String url;
}

const faucets = [
  Faucet(
    'Sepolia ETH',
    'https://cloud.google.com/application/web3/faucet/ethereum/sepolia',
  ),
  Faucet('Nile TRX / USDT', 'https://nileex.io/join/getJoinPage'),
  Faucet('Testnet4 BTC', 'https://mempool.space/testnet4/faucet'),
];

enum Fiat {
  usd('USD', r'$'),
  eur('EUR', '€'),
  aed('AED', 'AED '),
  cny('CNY', '¥'),
  kzt('KZT', '₸');

  const Fiat(this.code, this.sign);
  final String code;
  final String sign;

  static Fiat parse(String? code) =>
      values.firstWhere((f) => f.code == code, orElse: () => Fiat.usd);
}
