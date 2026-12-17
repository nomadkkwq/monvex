import { useEffect, useMemo } from 'react';
import { useQueries, useQuery } from '@tanstack/react-query';
import { listAssets, SPAM, getAsset, type AssetId } from '@/config';
import { addressFor, getHistory, getTxStatus } from '@/core/chains';
import { fromBaseUnits } from '@/core/amount';
import type { Tx } from '@/core/types';
import { getMode } from '@/env/mode';
import { useWallet } from '@/store/wallet';

export function isSpam(tx: Tx): boolean {
  if (tx.local) return false;
  if (tx.direction === 'in' && BigInt(tx.raw) === 0n) return true;
  if (tx.assetId === 'usdt-nile' && tx.direction === 'in') {
    const asset = getAsset(tx.assetId)!;
    return Number(fromBaseUnits(BigInt(tx.raw), asset.decimals)) < SPAM.usdtDustThreshold;
  }
  return false;
}

export function mergeHistory(remote: Tx[], pending: Tx[]): Tx[] {
  const seen = new Set(remote.map((t) => t.hash));
  const all = [...pending.filter((p) => !seen.has(p.hash)), ...remote];
  const unique = new Map<string, Tx>();
  for (const t of all) unique.set(`${t.assetId}:${t.hash}:${t.direction}`, t);
  return [...unique.values()].sort((a, b) => b.timestamp - a.timestamp);
}

const forMode = (pending: Tx[]) => {
  const mode = getMode();
  return pending.filter((p) => (p.mode ?? 'TESTNET') === mode);
};

export function useHistory(filter?: AssetId) {
  const addresses = useWallet((s) => s.addresses);
  const allPending = useWallet((s) => s.pending);
  const pending = useMemo(() => forMode(allPending), [allPending]);
  const prunePending = useWallet((s) => s.prunePending);
  const assets = filter ? listAssets().filter((a) => a.id === filter) : listAssets();

  const results = useQueries({
    queries: assets.map((a) => ({
      queryKey: ['history', a.id, addresses ? addressFor(a.id, addresses) : null],
      enabled: !!addresses,
      queryFn: () => getHistory(a.id, addressFor(a.id, addresses!)),
      staleTime: 30_000,
      refetchInterval: 45_000,
      retry: 1,
    })),
  });

  const remote = results.flatMap((r) => r.data ?? []);
  const remoteKey = remote.map((t) => t.hash).join(',');
  useEffect(() => {
    if (remote.length) prunePending(new Set(remote.filter((t) => t.status !== 'pending').map((t) => t.hash)));
  }, [remoteKey]);

  const ownPending = pending.filter((p) => !filter || p.assetId === filter);
  return {
    items: mergeHistory(remote, ownPending),
    loading: results.some((r) => r.isLoading),
    errorAssets: assets.filter((_, i) => results[i].isError).map((a) => a.id),
    refreshing: results.some((r) => r.isFetching),
    refetch: () => Promise.all(results.map((r) => r.refetch())),
  };
}

export function usePendingTracker() {
  const allPending = useWallet((s) => s.pending);
  const pending = useMemo(() => forMode(allPending), [allPending]);
  const setStatus = useWallet((s) => s.setPendingStatus);
  const open = pending.filter((p) => p.status === 'pending');
  useQuery({
    queryKey: ['pending-status', open.map((p) => p.hash).join(',')],
    enabled: open.length > 0,
    refetchInterval: 8000,
    queryFn: async () => {
      await Promise.all(
        open.map(async (p) => {
          const status = await getTxStatus(p.assetId, p.hash).catch(() => 'pending' as const);
          if (status !== 'pending') setStatus(p.hash, status);
        }),
      );
      return Date.now();
    },
  });
}
