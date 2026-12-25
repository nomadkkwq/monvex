"use client";

import { useState, type ReactNode } from "react";

import { ApiError } from "@/lib/api/client";
import { STATUS_LABEL, statusTone } from "@/lib/format";

export function StatusBadge({ status }: { status: string }) {
  const tone = statusTone(status);
  return <span className={`badge${tone === "neutral" ? "" : ` badge-${tone}`}`}>{STATUS_LABEL[status] ?? status}</span>;
}

export function Skeleton({ width = "100%", height = 16 }: { width?: number | string; height?: number }) {
  return <span className="skeleton" style={{ width, height }} aria-hidden="true" />;
}

/** Reserves the final height of a list while loading, so nothing jumps when data arrives. */
export function SkeletonRows({ rows = 4, height = 52 }: { rows?: number; height?: number }) {
  return (
    <div className="stack" aria-busy="true" aria-live="polite">
      <span className="visually-hidden">Loading…</span>
      {Array.from({ length: rows }, (_, i) => (
        <Skeleton key={i} height={height} />
      ))}
    </div>
  );
}

export function errorMessage(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.code === "NOT_CONFIGURED") return "This feature is not available yet: no licensed partner is configured.";
    if (error.code === "PROVIDER_UNAVAILABLE") return "A data provider is temporarily unavailable. Try again shortly.";
    if (error.code === "RATE_LIMITED") return "Too many attempts. Please wait a minute and try again.";
    return error.message;
  }
  return "Something went wrong. Please try again.";
}

export function ErrorState({ error, onRetry }: { error: unknown; onRetry?: () => void }) {
  const requestId = error instanceof ApiError ? error.requestId : undefined;
  return (
    <div className="alert alert-danger" role="alert">
      <p>{errorMessage(error)}</p>
      {requestId ? <p className="muted mono">Reference: {requestId}</p> : null}
      {onRetry ? (
        <button type="button" className="btn btn-secondary btn-sm" style={{ marginTop: 12 }} onClick={onRetry}>
          Try again
        </button>
      ) : null}
    </div>
  );
}

export function EmptyState({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div style={{ padding: "32px 0", textAlign: "center" }}>
      <p style={{ fontWeight: 600 }}>{title}</p>
      {children ? <div className="muted" style={{ marginTop: 8 }}>{children}</div> : null}
    </div>
  );
}

export function CopyButton({ value, label = "Copy" }: { value: string; label?: string }) {
  const [copied, setCopied] = useState(false);
  return (
    <button
      type="button"
      className="btn btn-secondary btn-sm"
      onClick={async () => {
        try {
          await navigator.clipboard.writeText(value);
          setCopied(true);
          window.setTimeout(() => setCopied(false), 1600);
        } catch {
          setCopied(false);
        }
      }}
    >
      <span aria-live="polite">{copied ? "Copied" : label}</span>
    </button>
  );
}

export function PageHeader({ title, description, actions }: { title: string; description?: string; actions?: ReactNode }) {
  return (
    <div style={{ display: "flex", flexWrap: "wrap", alignItems: "flex-end", gap: 16, marginBottom: 24 }}>
      <div style={{ flex: "1 1 320px" }}>
        <h1 style={{ fontSize: 28, letterSpacing: "-0.025em" }}>{title}</h1>
        {description ? (
          <p className="muted" style={{ marginTop: 6 }}>
            {description}
          </p>
        ) : null}
      </div>
      {actions}
    </div>
  );
}
