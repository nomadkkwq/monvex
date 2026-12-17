import AsyncStorage from '@react-native-async-storage/async-storage';
import { randomBytes } from '@noble/hashes/utils.js';
import { getAsset, type AssetId } from '@/config';
import { bytesToHex } from '@/core/bytes';
import { ChainError, type FeeEstimate, type Tx, type TxStatus } from '@/core/types';

export const LEDGER_KEY = 'monvex.demoLedger.v1';
export const RAMP_COUNTERPARTY = 'MONVEX Pay · DEMO';
export const SWAP_COUNTERPARTY = 'MONVEX Swap · DEMO';
const LEGACY_COUNTERPARTIES: Record<string, string> = { 'Qalqan Pay · DEMO': RAMP_COUNTERPARTY, 'Qalqan Swap · DEMO': SWAP_COUNTERPARTY };
export const isInternalCounterparty = (c: string) => c === RAMP_COUNTERPARTY || c === SWAP_COUNTERPARTY;
const renameLegacy = (c: string) => LEGACY_COUNTERPARTIES[c] ?? c;
export const CONFIRM_MS = 2500;

export const DEMO_FEES = {
  eth: { gasLimit: 21_000n, maxFeePerGas: 1_500_000_000n, maxPriorityFeePerGas: 1_000_000_000n },
  trxTransfer: 268_000n,
  trxActivation: 1_100_000n,
  usdtTransfer: 1_000_000n,
  usdtNewHolder: 2_000_000n,
  usdtErc20: 1_500_000n,
};

type Kind = 'transfer' | 'buy' | 'sell' | 'swap';

export type LedgerEntry = {
  hash: string;
  assetId: AssetId;
  kind: Kind;
  from: string;
  to: string;
  raw: string;
  fee: string;
  feeAssetId: AssetId;
  timestamp: number;
};

type LedgerState = { v: 1; balances: Record<string, string>; txs: LedgerEntry[] };

type Backend = { get(): string | null; set(v: string): void; remove(): void };

let memory: string | null = null;
const memoryBackend: Backend = {
  get: () => memory,
  set: (v) => {
    memory = v;
  },
  remove: () => {
    memory = null;
  },
};

function webBackend(): Backend | null {
  try {
    const s = globalThis.localStorage;
    if (!s) return null;
    return { get: () => s.getItem(LEDGER_KEY), set: (v) => s.setItem(LEDGER_KEY, v), remove: () => s.removeItem(LEDGER_KEY) };
  } catch {
    return null;
  }
}

const nativeBackend: Backend = {
  get: () => memory,
  set: (v) => {
    memory = v;
    AsyncStorage.setItem(LEDGER_KEY, v).catch(() => {});
  },
  remove: () => {
    memory = null;
    AsyncStorage.removeItem(LEDGER_KEY).catch(() => {});
  },
};

const web = webBackend();
let backend: Backend = web ?? nativeBackend;
let hydrated = web !== null;

export async function hydrateLedger() {
  if (hydrated) return;
  hydrated = true;
  const raw = await AsyncStorage.getItem(LEDGER_KEY).catch(() => null);
  if (raw !== null && memory === null) memory = raw;
}

export function useMemoryBackendForTests(raw: string | null = null) {
  memory = raw;
  backend = memoryBackend;
}

const listeners = new Set<() => void>();

function notify() {
  for (const l of listeners) l();
}

let storageHooked = false;

export function subscribeLedger(listener: () => void): () => void {
  listeners.add(listener);
  if (!storageHooked && typeof globalThis.addEventListener === 'function') {
    storageHooked = true;
    globalThis.addEventListener('storage', (e: Event) => {
      const key = (e as StorageEvent).key;
      if (key === LEDGER_KEY || key === null) notify();
    });
  }
  return () => {
    listeners.delete(listener);
  };
}

const empty = (): LedgerState => ({ v: 1, balances: {}, txs: [] });

function load(): LedgerState {
  const raw = backend.get();
  if (!raw) return empty();
  try {
    const s = JSON.parse(raw) as LedgerState;
    if (s?.v !== 1 || typeof s.balances !== 'object' || !Array.isArray(s.txs)) return empty();
    for (const tx of s.txs) {
      tx.from = renameLegacy(tx.from);
      tx.to = renameLegacy(tx.to);
    }
    return s;
  } catch {
    return empty();
  }
}

function save(s: LedgerState) {
  backend.set(JSON.stringify(s));
  notify();
}

export function resetLedger() {
  backend.remove();
  notify();
}

const norm = (assetId: AssetId, address: string) => (getAsset(assetId)!.chain === 'tron' ? address.trim() : address.trim().toLowerCase());
const balanceKey = (assetId: AssetId, address: string) => `${assetId}|${norm(assetId, address)}`;
const same = (assetId: AssetId, a: string, b: string) => norm(assetId, a) === norm(assetId, b);

const read = (s: LedgerState, assetId: AssetId, address: string) => BigInt(s.balances[balanceKey(assetId, address)] ?? '0');

function add(s: LedgerState, assetId: AssetId, address: string, delta: bigint) {
  const next = read(s, assetId, address) + delta;
  if (next < 0n) throw new ChainError('INSUFFICIENT_FUNDS');
  s.balances[balanceKey(assetId, address)] = next.toString();
}

function newHash(assetId: AssetId) {
  const hex = bytesToHex(randomBytes(32));
  return getAsset(assetId)!.chain === 'eth' ? '0x' + hex : hex;
}

const statusAt = (timestamp: number): TxStatus => (Date.now() - timestamp < CONFIRM_MS ? 'pending' : 'confirmed');

export async function ledgerBalance(assetId: AssetId, address: string): Promise<bigint> {
  return read(load(), assetId, address);
}

export async function ledgerHistory(assetId: AssetId, address: string): Promise<Tx[]> {
  const out: Tx[] = [];
  for (const e of [...load().txs].reverse()) {
    if (e.assetId !== assetId) continue;
    const isFrom = same(assetId, e.from, address);
    const isTo = same(assetId, e.to, address);
    if (!isFrom && !isTo) continue;
    const direction = isFrom && isTo ? 'self' : isFrom ? 'out' : 'in';
    out.push({
      hash: e.hash,
      assetId,
      direction,
      raw: e.raw,
      counterparty: direction === 'in' ? e.from : e.to,
      timestamp: e.timestamp,
      status: statusAt(e.timestamp),
      fee: isFrom && e.fee !== '0' ? e.fee : undefined,
      feeAssetId: e.feeAssetId,
    });
  }
  return out.sort((a, b) => b.timestamp - a.timestamp);
}

export async function ledgerTxStatus(hash: string): Promise<TxStatus> {
  const e = load().txs.find((t) => t.hash === hash);
  return e ? statusAt(e.timestamp) : 'failed';
}

export async function ledgerEstimateFee(assetId: AssetId, to: string | null): Promise<FeeEstimate> {
  const s = load();
  if (assetId === 'eth-sepolia') {
    const { gasLimit, maxFeePerGas, maxPriorityFeePerGas } = DEMO_FEES.eth;
    return { fee: gasLimit * maxFeePerGas, feeAssetId: 'eth-sepolia', eth: { gasLimit, maxFeePerGas, maxPriorityFeePerGas } };
  }
  if (assetId === 'trx-nile') {
    const activation = !!to && read(s, 'trx-nile', to) === 0n;
    return { fee: activation ? DEMO_FEES.trxActivation : DEMO_FEES.trxTransfer, feeAssetId: 'trx-nile', tron: { energy: 0n, bandwidth: 268n, activation } };
  }
  if (assetId === 'usdt-nile') {
    const newHolder = !to || read(s, 'usdt-nile', to) === 0n;
    return { fee: newHolder ? DEMO_FEES.usdtNewHolder : DEMO_FEES.usdtTransfer, feeAssetId: 'usdt-nile' };
  }
  if (assetId === 'usdt-sepolia') return { fee: DEMO_FEES.usdtErc20, feeAssetId: 'usdt-sepolia' };
  throw new ChainError('UNSUPPORTED');
}

export async function ledgerSend(assetId: AssetId, from: string, to: string, amount: bigint, fee: FeeEstimate): Promise<string> {
  const asset = getAsset(assetId);
  if (!asset?.canSend) throw new ChainError('UNSUPPORTED');
  if (amount <= 0n || fee.fee < 0n) throw new ChainError('BAD_AMOUNT');
  const s = load();
  add(s, assetId, from, -amount);
  add(s, fee.feeAssetId, from, -fee.fee);
  add(s, assetId, to, amount);
  const hash = newHash(assetId);
  s.txs.push({ hash, assetId, kind: 'transfer', from, to, raw: amount.toString(), fee: fee.fee.toString(), feeAssetId: fee.feeAssetId, timestamp: Date.now() });
  save(s);
  return hash;
}

export async function ledgerRamp(kind: 'buy' | 'sell', assetId: AssetId, address: string, amount: bigint): Promise<string> {
  if (amount <= 0n) throw new ChainError('BAD_AMOUNT');
  const s = load();
  add(s, assetId, address, kind === 'buy' ? amount : -amount);
  const hash = newHash(assetId);
  s.txs.push({
    hash,
    assetId,
    kind,
    from: kind === 'buy' ? RAMP_COUNTERPARTY : address,
    to: kind === 'buy' ? address : RAMP_COUNTERPARTY,
    raw: amount.toString(),
    fee: '0',
    feeAssetId: assetId,
    timestamp: Date.now(),
  });
  save(s);
  return hash;
}

export type SwapLeg = { assetId: AssetId; address: string; amount: bigint };

export async function ledgerSwap(give: SwapLeg, take: SwapLeg): Promise<string> {
  if (give.assetId === take.assetId) throw new ChainError('SAME_ASSET');
  if (give.amount <= 0n || take.amount <= 0n) throw new ChainError('BAD_AMOUNT');
  const s = load();
  add(s, give.assetId, give.address, -give.amount);
  add(s, take.assetId, take.address, take.amount);
  const timestamp = Date.now();
  const giveHash = newHash(give.assetId);
  s.txs.push({ hash: giveHash, assetId: give.assetId, kind: 'swap', from: give.address, to: SWAP_COUNTERPARTY, raw: give.amount.toString(), fee: '0', feeAssetId: give.assetId, timestamp });
  s.txs.push({ hash: newHash(take.assetId), assetId: take.assetId, kind: 'swap', from: SWAP_COUNTERPARTY, to: take.address, raw: take.amount.toString(), fee: '0', feeAssetId: take.assetId, timestamp });
  save(s);
  return giveHash;
}
