import { useQuery } from '@tanstack/react-query';
import { ENV, PRICES, type CoingeckoId } from '@/config';
import { isDemo } from '@/env/mode';
import { useWallet } from '@/store/wallet';
import { syntheticSeries } from './chart';
import { fetchJson } from './http';

export type PriceData = {
  rates: Record<CoingeckoId, Record<string, number>>;
  change24h: Record<CoingeckoId, number>;
  updatedAt: number;
  synthetic?: boolean;
};

type CgResponse = Record<string, Record<string, number>>;

export async function fetchPrices(): Promise<PriceData> {
  const url = `${PRICES.url}?ids=${PRICES.ids.join(',')}&vs_currencies=${PRICES.vs.join(',')}&include_24hr_change=true`;
  const res = await fetchJson<CgResponse>(url, { headers: ENV.coingeckoKey ? { 'x-cg-demo-api-key': ENV.coingeckoKey } : {} });
  const rates = {} as PriceData['rates'];
  const change24h = {} as PriceData['change24h'];
  for (const id of PRICES.ids) {
    const row = res[id];
    if (!row || typeof row.usd !== 'number') throw new Error('PRICES_INCOMPLETE');
    rates[id] = Object.fromEntries(PRICES.vs.map((v) => [v, row[v]]));
    change24h[id] = row.usd_24h_change ?? 0;
  }
  return { rates, change24h, updatedAt: Date.now() };
}

export const DEMO_USD: Record<CoingeckoId, number> = { ethereum: 3000, tron: 0.25, tether: 1, bitcoin: 90000 };
const DEMO_FX: Record<string, number> = { usd: 1, aed: 3.6725, cny: 7.2, kzt: 510, eur: 0.95 };

export function demoPrices(): PriceData {
  const rates = {} as PriceData['rates'];
  const change24h = {} as PriceData['change24h'];
  for (const id of PRICES.ids) {
    rates[id] = Object.fromEntries(PRICES.vs.map((v) => [v, DEMO_USD[id] * (DEMO_FX[v] ?? 1)]));
    const day = syntheticSeries(id, '1D', DEMO_USD[id]);
    change24h[id] = (day[day.length - 1] / day[0] - 1) * 100;
  }
  return { rates, change24h, updatedAt: Date.now(), synthetic: true };
}

async function loadPrices(): Promise<PriceData> {
  if (!isDemo()) return fetchPrices();
  try {
    return await fetchPrices();
  } catch {
    return demoPrices();
  }
}

export function usePrices() {
  const stored = useWallet((s) => s.prices);
  const cached = stored?.synthetic && !isDemo() ? null : stored;
  const setPrices = useWallet((s) => s.setPrices);
  const q = useQuery({
    queryKey: ['prices'],
    queryFn: async () => {
      const p = await loadPrices();
      setPrices(p);
      return p;
    },
    staleTime: PRICES.cacheMs,
    refetchInterval: PRICES.cacheMs,
    retry: 1,
  });
  const data = q.data ?? cached;
  const stale = !!data && (q.isError || Date.now() - data.updatedAt > PRICES.cacheMs * 3);
  return { data, stale, isLoading: q.isLoading && !data, isError: q.isError, refetch: q.refetch };
}
