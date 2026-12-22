"use client";

import { useId, useState, type KeyboardEvent, type PointerEvent } from "react";

import { nearestIndex, project, type Series } from "@/lib/chart";
import type { ChartRange } from "@/lib/api/types";
import { formatFiat } from "@/lib/format";

import styles from "./price-chart.module.css";

const W = 800;
const H = 180;
export const RANGES: { value: ChartRange; label: string }[] = [
  { value: "1D", label: "24h" },
  { value: "1W", label: "Week" },
  { value: "1M", label: "Month" },
  { value: "1Y", label: "Year" },
];

export function RangePicker({ value, onChange }: { value: ChartRange; onChange: (range: ChartRange) => void }) {
  return (
    <div className={styles.ranges} role="radiogroup" aria-label="Chart period">
      {RANGES.map((r) => (
        <button
          key={r.value}
          type="button"
          role="radio"
          aria-checked={r.value === value}
          className={styles.range}
          onClick={() => onChange(r.value)}
        >
          {r.label}
        </button>
      ))}
    </div>
  );
}

function when(time: number, range: ChartRange): string {
  return new Intl.DateTimeFormat("en-GB", {
    dateStyle: "medium",
    ...(range === "1D" || range === "1W" ? { timeStyle: "short" } : {}),
  }).format(time);
}

/** One value over time. Point, touch or use the arrow keys to read a moment; the same data is in the table below. */
export function PriceChart({ series, range, currency }: { series: Series; range: ChartRange; currency: string }) {
  const [picked, setPicked] = useState<number | null>(null);
  const gradient = useId();
  const { points } = series;
  if (points.length < 2) return null;

  const xy = project(points, W, H);
  const line = xy.map((p, i) => `${i ? "L" : "M"}${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join("");
  const values = points.map((p) => p.value);
  const low = formatFiat(Math.min(...values), currency);
  const high = formatFiat(Math.max(...values), currency);
  const index = picked !== null && picked < points.length ? picked : null;
  const last = points.length - 1;
  const mark = xy[index ?? last]!;

  const pick = (e: PointerEvent<SVGSVGElement>) => {
    const box = e.currentTarget.getBoundingClientRect();
    setPicked(nearestIndex(points, (e.clientX - box.left) / box.width));
  };
  const step = (e: KeyboardEvent) => {
    const from = index ?? last;
    const next = { ArrowLeft: from - 1, ArrowRight: from + 1, Home: 0, End: last }[e.key];
    if (next === undefined) return;
    e.preventDefault();
    setPicked(Math.min(last, Math.max(0, next)));
  };

  return (
    <div>
      <div className={`${styles.head} tabular`} aria-live="polite">
        {index === null ? (
          <>
            <span>Low {low}</span>
            <span>High {high}</span>
          </>
        ) : (
          <>
            <strong>{formatFiat(points[index]!.value, currency)}</strong>
            <span>{when(points[index]!.time, range)}</span>
          </>
        )}
      </div>
      <svg
        className={styles.plot}
        viewBox={`0 0 ${W} ${H}`}
        preserveAspectRatio="none"
        role="img"
        tabIndex={0}
        aria-label={`From ${formatFiat(values[0]!, currency)} to ${formatFiat(values[last]!, currency)}. Low ${low}, high ${high}.`}
        onPointerMove={pick}
        onPointerDown={pick}
        onPointerLeave={() => setPicked(null)}
        onKeyDown={step}
        onBlur={() => setPicked(null)}
      >
        <defs>
          <linearGradient id={gradient} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stopColor="var(--accent)" stopOpacity="0.18" />
            <stop offset="1" stopColor="var(--accent)" stopOpacity="0" />
          </linearGradient>
        </defs>
        <g className={styles.reveal} key={`${range}-${points[0]!.time}`}>
          <path d={`${line}L${xy[last]!.x} ${H}L${xy[0]!.x} ${H}Z`} fill={`url(#${gradient})`} />
          <path className={styles.line} d={line} vectorEffect="non-scaling-stroke" />
        </g>
        {index !== null ? (
          <line className={styles.cursor} x1={mark.x} x2={mark.x} y1="0" y2={H} vectorEffect="non-scaling-stroke" />
        ) : null}
        {/* A zero-length round stroke stays a circle although the drawing is stretched to the card width. */}
        <path d={`M${mark.x} ${mark.y}h0`} stroke="var(--surface-1)" strokeWidth="12" strokeLinecap="round" vectorEffect="non-scaling-stroke" />
        <path d={`M${mark.x} ${mark.y}h0`} stroke="var(--accent)" strokeWidth="8" strokeLinecap="round" vectorEffect="non-scaling-stroke" />
      </svg>
      <details className={styles.table}>
        <summary>Show as table</summary>
        <div className={styles.scroll} tabIndex={0} role="region" aria-label="Chart data">
          <table className="table tabular">
            <thead>
              <tr>
                <th scope="col">Time</th>
                <th scope="col">Value</th>
              </tr>
            </thead>
            <tbody>
              {points.map((p) => (
                <tr key={p.time}>
                  <td>{when(p.time, range)}</td>
                  <td>{formatFiat(p.value, currency)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </div>
  );
}
