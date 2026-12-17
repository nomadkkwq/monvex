import { useQueries } from '@tanstack/react-query';
import { ENV, getAsset, type AssetId, type CoingeckoId, type Fiat } from '@/config';
import { fromBaseUnits } from '@/core/amount';
import { isDemo } from '@/env/mode';
import { fetchJson } from './http';
import type { PriceData } from './prices';

export type ChartRange = '1D' | '1W' | '1M' | '1Y';
export const CHART_RANGES: ChartRange[] = ['1D', '1W', '1M', '1Y'];
export const CHART_POINTS = 60;

const DAY = 86_400_000;
const DAYS: Record<ChartRange, number> = { '1D': 1, '1W': 7, '1M': 30, '1Y': 365 };
const VOL: Record<CoingeckoId, number> = { bitcoin: 0.028, ethereum: 0.038, tron: 0.03, tether: 0.0004 };
const DRIFT: Record<CoingeckoId, number> = { bitcoin: 0.0016, ethereum: 0.0012, tron: 0.0014, tether: 0 };

function hash(text: string) {
  let h = 2166136261;
  for (let i = 0; i < text.length; i++) {
    h ^= text.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function rng(seed: number) {
  let a = seed;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function chartTimes(range: ChartRange, now = Date.now()): number[] {
  const span = DAYS[range] * DAY;
  return Array.from({ length: CHART_POINTS }, (_, i) => now - span + (i * span) / (CHART_POINTS - 1));
}

export function syntheticSeries(id: CoingeckoId, range: ChartRange, endPrice: number, now = Date.now()): number[] {
  const step = DAYS[range] / (CHART_POINTS - 1);
  const next = rng(hash(`${id}:${range}:${Math.floor(now / 3_600_000)}`));
  const sigma = VOL[id] * Math.sqrt(step);
  const logs = new Array<number>(CHART_POINTS).fill(0);
  for (let i = CHART_POINTS - 2; i >= 0; i--) {
    const z = Math.sqrt(-2 * Math.log(next() || 1e-9)) * Math.cos(2 * Math.PI * next());
    logs[i] = logs[i + 1] - (DRIFT[id] * step + sigma * z);
    if (id === 'tether') logs[i] = Math.max(-0.002, Math.min(0.002, logs[i]));
  }
  const smooth = logs.map((_, i) => {
    const from = Math.max(0, i - 2);
    const to = Math.min(logs.length - 1, i + 2);
    let sum = 0;
    for (let k = from; k <= to; k++) sum += logs[k];
    return sum / (to - from + 1);
  });
  const end = smooth[smooth.length - 1];
  return smooth.map((l) => endPrice * Math.exp(l - end));
}

function resample(points: [number, number][], times: number[]): number[] {
  const sorted = [...points].sort((a, b) => a[0] - b[0]);
  let j = 0;
  return times.map((t) => {
    while (j < sorted.length - 2 && sorted[j + 1][0] < t) j++;
    const [t0, v0] = sorted[j];
    const [t1, v1] = sorted[Math.min(j + 1, sorted.length - 1)];
    if (t <= t0 || t1 === t0) return v0;
    if (t >= t1) return v1;
    return v0 + ((v1 - v0) * (t - t0)) / (t1 - t0);
  });
}

type Series = { usd: number[]; live: boolean };

export async function loadSeries(id: CoingeckoId, range: ChartRange, fallbackUsd: number): Promise<Series> {
  const times = chartTimes(range);
  try {
    const url = `https://api.coingecko.com/api/v3/coins/${id}/market_chart?vs_currency=usd&days=${DAYS[range]}`;
    const res = await fetchJson<{ prices?: [number, number][] }>(url, {
      headers: ENV.coingeckoKey ? { 'x-cg-demo-api-key': ENV.coingeckoKey } : {},
      timeoutMs: 8000,
    });
    if (!res.prices || res.prices.length < 2) throw new Error('EMPTY');
    return { usd: resample(res.prices, times), live: true };
  } catch (e) {
    if (!isDemo()) throw e;
    return { usd: syntheticSeries(id, range, fallbackUsd), live: false };
  }
}

export type Holding = { assetId: AssetId; raw: bigint | null };

export type ChartResult = {
  values: number[];
  times: number[];
  change: number;
  changePct: number;
  loading: boolean;
  live: boolean;
  empty: boolean;
  error: boolean;
  retry: () => void;
};

export function usePortfolioChart(range: ChartRange, holdings: Holding[], prices: PriceData | null | undefined, currency: Fiat, focus: AssetId | null): ChartResult {
  const times = chartTimes(range);
  const relevant = focus ? holdings.filter((h) => h.assetId === focus) : holdings.filter((h) => h.raw !== null && h.raw > 0n);
  const ids = [...new Set(relevant.map((h) => getAsset(h.assetId)!.coingeckoId))];
  const queries = useQueries({
    queries: ids.map((id) => ({
      queryKey: ['chart', id, range],
      queryFn: () => loadSeries(id, range, prices?.rates[id]?.usd ?? 1),
      enabled: !!prices,
      staleTime: 10 * 60_000,
      gcTime: 30 * 60_000,
      retry: 1,
    })),
  });

  const loading = !prices || queries.some((q) => q.isLoading);
  const fx = prices ? (prices.rates.tether?.[currency.toLowerCase()] ?? 1) / (prices.rates.tether?.usd ?? 1) : 1;
  const byId = new Map(ids.map((id, i) => [id, queries[i]?.data]));

  let values = new Array<number>(times.length).fill(0);
  if (focus) {
    const series = byId.get(getAsset(focus)!.coingeckoId);
    values = series ? series.usd.map((p) => p * fx) : values;
  } else {
    for (const h of relevant) {
      const asset = getAsset(h.assetId)!;
      const series = byId.get(asset.coingeckoId);
      if (!series || h.raw === null) continue;
      const units = Number(fromBaseUnits(h.raw, asset.decimals));
      series.usd.forEach((p, i) => {
        values[i] += units * p * fx;
      });
    }
  }

  const first = values[0] ?? 0;
  const last = values[values.length - 1] ?? 0;
  return {
    values,
    times,
    change: last - first,
    changePct: first > 0 ? ((last - first) / first) * 100 : 0,
    loading,
    live: queries.length > 0 && queries.every((q) => q.data?.live),
    empty: !focus && relevant.length === 0,
    error: queries.some((q) => q.isError),
    retry: () => queries.forEach((q) => q.isError && q.refetch()),
  };
}
