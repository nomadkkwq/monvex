import { useQueries, useQueryClient } from '@tanstack/react-query';
import { listAssets, type AssetId } from '@/config';
import { addressFor, getBalance } from '@/core/chains';
import { getMode } from '@/env/mode';
import { useWallet } from '@/store/wallet';

export type BalanceState = {
  assetId: AssetId;
  raw: bigint | null;
  loading: boolean;
  error: boolean;
  fromCache: boolean;
  updatedAt: number | null;
};

export function useBalances() {
  const addresses = useWallet((s) => s.addresses);
  const cache = useWallet((s) => s.balances);
  const setBalance = useWallet((s) => s.setBalance);
  const client = useQueryClient();

  const results = useQueries({
    queries: listAssets().map((a) => ({
      queryKey: ['balance', a.id, addresses ? addressFor(a.id, addresses) : null],
      enabled: !!addresses,
      queryFn: async () => {
        const raw = await getBalance(a.id, addressFor(a.id, addresses!));
        setBalance(a.id, raw);
        return raw.toString();
      },
      staleTime: 20_000,
      refetchInterval: 30_000,
      retry: 1,
    })),
  });

  const balances: BalanceState[] = listAssets().map((a, i) => {
    const q = results[i];
    const entry = cache[a.id];
    const cached = entry && entry.mode === getMode() ? entry : undefined;
    const live = q.data !== undefined && !q.isError;
    const raw = live ? BigInt(q.data as string) : cached ? BigInt(cached.raw) : null;
    return {
      assetId: a.id,
      raw,
      loading: q.isLoading && !cached,
      error: q.isError,
      fromCache: !live && !!cached,
      updatedAt: live ? q.dataUpdatedAt : (cached?.updatedAt ?? null),
    };
  });

  const refetch = () =>
    Promise.all([client.invalidateQueries({ queryKey: ['balance'] }), client.invalidateQueries({ queryKey: ['prices'] }), client.invalidateQueries({ queryKey: ['history'] })]);

  return {
    balances,
    byId: (id: AssetId) => balances.find((b) => b.assetId === id)!,
    anyError: balances.some((b) => b.error),
    loading: balances.some((b) => b.loading),
    refreshing: results.some((r) => r.isFetching),
    refetch,
  };
}
