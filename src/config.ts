export const APP_NAME = 'Qalqan';
export const APP_SCHEME = 'qalqan';
export const BUNDLE_ID = 'com.company.wallet';

export const ENV = {
  ethRpcUrl: process.env.EXPO_PUBLIC_ETH_RPC_URL ?? '',
  etherscanKey: process.env.EXPO_PUBLIC_ETHERSCAN_KEY ?? '',
  trongridKey: process.env.EXPO_PUBLIC_TRONGRID_KEY ?? '',
  coingeckoKey: process.env.EXPO_PUBLIC_COINGECKO_KEY ?? '',
};

export type ChainId = 'eth' | 'tron' | 'btc';
export type AssetId = 'eth-sepolia' | 'trx-nile' | 'usdt-nile' | 'usdt-sepolia' | 'btc-testnet';
export type Fiat = 'USD' | 'AED' | 'CNY' | 'KZT' | 'EUR';
export type CoingeckoId = 'ethereum' | 'tron' | 'tether' | 'bitcoin';

export const FIATS: Fiat[] = ['USD', 'AED', 'CNY', 'KZT', 'EUR'];

const DEMO_PAGE = (() => {
  try {
    const w = globalThis as unknown as { document?: unknown; name?: string; location?: { search?: string } };
    if (typeof w.document === 'undefined') return false;
    return /[?&]device=[a-z0-9_-]+/i.test(w.location?.search ?? '') || String(w.name ?? '').startsWith('qalqan-device:');
  } catch {
    return false;
  }
})();

export const PATHS = {
  eth: "m/44'/60'/0'/0/0",
  tron: "m/44'/195'/0'/0/0",
  btc: "m/84'/1'/0'/0/0",
  btcMainnet: "m/84'/0'/0'/0/0",
} as const;

export const ETH = {
  chainId: 11155111,
  networkName: 'Ethereum Sepolia',
  rpcUrls: [
    ENV.ethRpcUrl,
    'https://ethereum-sepolia-rpc.publicnode.com',
    'https://sepolia.drpc.org',
    'https://rpc.sepolia.org',
  ].filter((u, i, all) => u.length > 0 && all.indexOf(u) === i),
  etherscanApi: 'https://api.etherscan.io/v2/api',
  explorer: 'https://sepolia.etherscan.io',
  gasLimitTransfer: 21000n,
};

// Nile USDT: take the address from the official Nile faucet (nileex.io) and check it on nile.tronscan.org before use.
export const TRON_NILE_USDT_CONTRACT = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';

export const TRON = {
  networkName: 'TRON Nile',
  api: 'https://nile.trongrid.io',
  explorer: 'https://nile.tronscan.org/#',
  usdtContract: TRON_NILE_USDT_CONTRACT,
  feeLimitSun: 100_000_000n,
  defaultUsdtEnergy: 65_000n,
  newHolderUsdtEnergy: 130_000n,
  trxTransferBytes: 270n,
  trc20TransferBytes: 350n,
  activationFeeSun: 1_100_000n,
  txExpirationMaxMs: 10 * 60 * 1000,
};

export const BTC = {
  networkName: 'Bitcoin Testnet4',
  apis: ['https://mempool.space/testnet4/api', 'https://mempool.space/testnet/api'],
  explorer: 'https://mempool.space/testnet4',
};

export type AssetConfig = {
  id: AssetId;
  chain: ChainId;
  symbol: string;
  name: string;
  network: string;
  decimals: number;
  native: boolean;
  feeAsset: AssetId;
  coingeckoId: CoingeckoId;
  color: string;
  canSend: boolean;
  glyph: string;
  standard?: string;
  demoOnly?: boolean;
};

export const ALL_ASSETS: AssetConfig[] = [
  { id: 'usdt-nile', chain: 'tron', symbol: 'USDT', name: 'Tether USD', network: 'TRON Nile · TRC-20', standard: 'TRC-20', decimals: 6, native: false, feeAsset: 'trx-nile', coingeckoId: 'tether', color: '#26A17B', canSend: true, glyph: '₮' },
  { id: 'usdt-sepolia', chain: 'eth', symbol: 'USDT', name: 'Tether USD', network: 'Ethereum Sepolia · ERC-20', standard: 'ERC-20', decimals: 6, native: false, feeAsset: 'eth-sepolia', coingeckoId: 'tether', color: '#26A17B', canSend: true, glyph: '₮', demoOnly: true },
  { id: 'eth-sepolia', chain: 'eth', symbol: 'ETH', name: 'Ethereum', network: 'Ethereum Sepolia', decimals: 18, native: true, feeAsset: 'eth-sepolia', coingeckoId: 'ethereum', color: '#627EEA', canSend: true, glyph: 'Ξ' },
  { id: 'trx-nile', chain: 'tron', symbol: 'TRX', name: 'TRON', network: 'TRON Nile', decimals: 6, native: true, feeAsset: 'trx-nile', coingeckoId: 'tron', color: '#EB0029', canSend: true, glyph: 'T' },
  { id: 'btc-testnet', chain: 'btc', symbol: 'BTC', name: 'Bitcoin', network: 'Bitcoin Testnet4', decimals: 8, native: true, feeAsset: 'btc-testnet', coingeckoId: 'bitcoin', color: '#F7931A', canSend: false, glyph: '₿' },
];

export const ASSETS: AssetConfig[] = ALL_ASSETS.filter((a) => !a.demoOnly || DEMO_PAGE);

export const getAsset = (id: string): AssetConfig | undefined => ALL_ASSETS.find((a) => a.id === id);

export const networksOf = (symbol: string) => ASSETS.filter((a) => a.symbol === symbol);

export const ASSET_GROUPS: { symbol: string; assets: AssetConfig[] }[] = ASSETS.reduce<{ symbol: string; assets: AssetConfig[] }[]>((acc, a) => {
  const g = acc.find((x) => x.symbol === a.symbol);
  if (g) g.assets.push(a);
  else acc.push({ symbol: a.symbol, assets: [a] });
  return acc;
}, []);

export const EXPLORER = {
  tx: (chain: ChainId, hash: string) =>
    chain === 'eth' ? `${ETH.explorer}/tx/${hash}` : chain === 'tron' ? `${TRON.explorer}/transaction/${hash}` : `${BTC.explorer}/tx/${hash}`,
  address: (chain: ChainId, address: string) =>
    chain === 'eth' ? `${ETH.explorer}/address/${address}` : chain === 'tron' ? `${TRON.explorer}/address/${address}` : `${BTC.explorer}/address/${address}`,
};

export const FAUCETS = [
  { id: 'sepolia', label: 'Sepolia ETH', url: 'https://cloud.google.com/application/web3/faucet/ethereum/sepolia' },
  { id: 'nile', label: 'Nile TRX / USDT', url: 'https://nileex.io/join/getJoinPage' },
  { id: 'btc', label: 'Testnet4 BTC', url: 'https://mempool.space/testnet4/faucet' },
];

export const PRICES = {
  url: 'https://api.coingecko.com/api/v3/simple/price',
  ids: ['ethereum', 'tron', 'tether', 'bitcoin'] as CoingeckoId[],
  vs: ['usd', 'aed', 'cny', 'kzt', 'eur'],
  cacheMs: 60_000,
};

export const RAMP = {
  minUsd: 20,
  maxUsd: 2000,
  providerFeePct: 2.5,
  networkFeeUsd: { 'usdt-nile': 1, 'usdt-sepolia': 1.5, 'eth-sepolia': 1.5, 'trx-nile': 0.3, 'btc-testnet': 2 } as Record<AssetId, number>,
  quoteTtlSec: 30,
  demoCardLast4: '4242',
};

export const SPAM = {
  usdtDustThreshold: 0.1,
};

export const SECURITY = {
  pinLength: 6,
  scrypt: { N: 2 ** 14, r: 8, p: 1, dkLen: 32 },
  lockouts: [
    { after: 10, ms: 15 * 60_000 },
    { after: 5, ms: 60_000 },
  ],
  autoLockOptions: [0, 60, 300],
  defaultAutoLockSec: 60,
  resetWords: { ru: 'УДАЛИТЬ', en: 'DELETE', zh: 'DELETE', ar: 'DELETE' } as Record<string, string>,
};

export const HTTP_TIMEOUT_MS = 15_000;
