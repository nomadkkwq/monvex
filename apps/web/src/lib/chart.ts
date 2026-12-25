// Pure helpers for price charts. Values are for drawing only, never for payments.

export interface Point {
  time: number;
  value: number;
}

export interface Series {
  points: Point[];
  synthetic: boolean;
}

export function parseSeries(raw: { points: [number, string][]; synthetic: boolean }): Series {
  const points = raw.points
    .map(([time, value]) => ({ time, value: Number(value) }))
    .filter((p) => Number.isFinite(p.time) && Number.isFinite(p.value))
    .sort((a, b) => a.time - b.time);
  return { points, synthetic: raw.synthetic };
}

/**
 * Value of fixed holdings over time, at the moments of the series that starts last. Between two points the earlier
 * price holds. One missing series gives an empty result: a partial sum would be a wrong total.
 */
export function combineSeries(parts: { amount: number; series: Series }[]): Series {
  const synthetic = parts.some((p) => p.series.synthetic);
  if (parts.length === 0 || parts.some((p) => p.series.points.length < 2)) return { points: [], synthetic };
  const start = (p: { series: Series }) => p.series.points[0]!.time;
  const base = parts.reduce((a, b) => (start(b) > start(a) ? b : a)).series.points;
  const at = parts.map(() => 0);
  const points = base.map(({ time }) => ({
    time,
    value: parts.reduce((sum, { amount, series }, i) => {
      const pts = series.points;
      while (at[i]! + 1 < pts.length && pts[at[i]! + 1]!.time <= time) at[i]!++;
      return sum + amount * pts[at[i]!]!.value;
    }, 0),
  }));
  return { points, synthetic };
}

/** Places points in a width x height box with room for the end marker. */
export function project(points: Point[], width: number, height: number, pad = 8): { x: number; y: number }[] {
  const first = points[0]!.time;
  const span = points.at(-1)!.time - first || 1;
  const values = points.map((p) => p.value);
  const low = Math.min(...values);
  const range = Math.max(...values) - low;
  return points.map((p) => ({
    x: pad + ((p.time - first) / span) * (width - 2 * pad),
    y: height - pad - (range === 0 ? 0.5 : (p.value - low) / range) * (height - 2 * pad),
  }));
}

export function nearestIndex(points: Point[], share: number): number {
  const first = points[0]!.time;
  const t = first + (points.at(-1)!.time - first) * Math.min(1, Math.max(0, share));
  let best = 0;
  for (let i = 1; i < points.length; i++) {
    if (Math.abs(points[i]!.time - t) <= Math.abs(points[best]!.time - t)) best = i;
  }
  return best;
}
