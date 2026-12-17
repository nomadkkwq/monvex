import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import type { AssetId, ChainId } from '@/config';
import type { Addresses } from '@/core/derive';
import type { Tx, TxStatus } from '@/core/types';
import type { PriceData } from '@/services/prices';
import { getMode, type AppMode } from '@/env/mode';
import { persistStorage } from './storage';

export type CachedBalance = { raw: string; updatedAt: number; mode?: AppMode };
export type Recipient = { chain: ChainId; address: string; at: number };

type WalletState = {
  addresses: Addresses | null;
  balances: Partial<Record<AssetId, CachedBalance>>;
  prices: PriceData | null;
  pending: Tx[];
  recipients: Recipient[];
  setAddresses: (a: Addresses) => void;
  setBalance: (id: AssetId, raw: bigint) => void;
  setPrices: (p: PriceData) => void;
  addPending: (tx: Tx) => void;
  setPendingStatus: (hash: string, status: TxStatus) => void;
  prunePending: (knownHashes: Set<string>) => void;
  addRecipient: (chain: ChainId, address: string) => void;
  reset: () => void;
};

const initial = { addresses: null, balances: {}, prices: null, pending: [], recipients: [] };

export const useWallet = create<WalletState>()(
  persist(
    (set) => ({
      ...initial,
      setAddresses: (addresses) => set({ addresses }),
      setBalance: (id, raw) => set((s) => ({ balances: { ...s.balances, [id]: { raw: raw.toString(), updatedAt: Date.now(), mode: getMode() } } })),
      setPrices: (prices) => set({ prices }),
      addPending: (tx) => set((s) => ({ pending: [{ ...tx, mode: getMode() }, ...s.pending.filter((p) => p.hash !== tx.hash)] })),
      setPendingStatus: (hash, status) => set((s) => ({ pending: s.pending.map((p) => (p.hash === hash ? { ...p, status } : p)) })),
      prunePending: (known) =>
        set((s) => ({ pending: s.pending.filter((p) => !known.has(p.hash) && Date.now() - p.timestamp < 7 * 24 * 3600_000) })),
      addRecipient: (chain, address) =>
        set((s) => ({ recipients: [{ chain, address, at: Date.now() }, ...s.recipients.filter((r) => r.address !== address)].slice(0, 50) })),
      reset: () => set(initial),
    }),
    {
      name: 'wallet.v1',
      storage: persistStorage,
      partialize: ({ addresses, balances, prices, pending, recipients }) => ({ addresses, balances, prices, pending, recipients }),
    },
  ),
);
