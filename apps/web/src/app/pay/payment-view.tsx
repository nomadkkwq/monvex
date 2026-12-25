"use client";

import { useSearchParams } from "next/navigation";
import { useEffect, useMemo, useState, type FormEvent } from "react";

import { QrCode } from "@/components/qr-code";
import { CopyButton, ErrorState, Skeleton, StatusBadge, errorMessage } from "@/components/ui";
import { ApiError, createApiClient } from "@/lib/api/client";
import { endpoints } from "@/lib/api/endpoints";
import type { PublicPaymentRequest } from "@/lib/api/types";
import { formatCrypto, timeUntil } from "@/lib/format";

import styles from "./pay.module.css";

/** For payers whose wallet does not tell MONVEX about the payment. The server checks the hash on the blockchain. */
export function SubmitPayment({ verifying, onSubmit }: { verifying: boolean; onSubmit: (hash: string) => Promise<boolean> }) {
  const [hash, setHash] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      if (await onSubmit(hash.trim())) setHash("");
      else setError("This transaction does not pay this request: the recipient, coin, amount or date is different.");
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <form className={styles.field} onSubmit={submit}>
      {verifying ? (
        <p className="alert" role="status">
          Payment received by the server. It is waiting for confirmations on the blockchain.
        </p>
      ) : null}
      <label htmlFor="tx-hash" className="muted">
        {verifying ? "Wrong transaction? Enter another hash" : "Already paid? Enter the transaction hash"}
      </label>
      <input
        id="tx-hash"
        className="input mono"
        value={hash}
        maxLength={130}
        spellCheck={false}
        autoComplete="off"
        aria-invalid={error ? true : undefined}
        aria-describedby="tx-hash-hint"
        onChange={(e) => setHash(e.target.value)}
      />
      <span id="tx-hash-hint" className={error ? "field-error" : "field-hint"} aria-live="polite">
        {error ?? "Your wallet shows it in the details of the payment. It is public and safe to share."}
      </span>
      <button type="submit" className="btn btn-secondary btn-sm" disabled={busy || hash.trim().length < 10}>
        {busy ? "Checking the blockchain…" : "Check payment"}
      </button>
    </form>
  );
}

const POLL_MS = 10_000;
const LIVE_STATUSES = new Set(["open", "pending_verification"]);
const PUBLIC_ID = /^[A-Za-z0-9_-]{6,64}$/;

const noTokens = { getAccess: () => null, getRefresh: () => null, save: () => undefined, clear: () => undefined };

export function PaymentView() {
  const id = useSearchParams().get("id") ?? "";
  const api = useMemo(() => endpoints(createApiClient({ tokens: noTokens, getMode: () => "TESTNET" })), []);
  const [data, setData] = useState<PublicPaymentRequest | null>(null);
  const [error, setError] = useState<unknown>(null);
  const [now, setNow] = useState(() => Date.now());
  const validId = PUBLIC_ID.test(id);

  useEffect(() => {
    if (!validId) return;
    let timer: number | undefined;
    let cancelled = false;
    const load = async () => {
      try {
        const next = await api.publicPaymentRequest(id);
        if (cancelled) return;
        setData(next);
        setError(null);
        setNow(Date.now());
        if (LIVE_STATUSES.has(next.status)) timer = window.setTimeout(load, POLL_MS);
      } catch (err) {
        if (cancelled) return;
        setError(err);
        if (err instanceof ApiError && err.retryable) timer = window.setTimeout(load, POLL_MS * 3);
      }
    };
    void load();
    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [api, id, validId]);

  if (!validId) {
    return (
      <div className={`card ${styles.card}`}>
        <h1 className={styles.title}>Payment request not found</h1>
        <p className="muted">The link is incomplete. Ask the recipient to send it again.</p>
      </div>
    );
  }
  if (error && !data) {
    const notFound = error instanceof ApiError && error.status === 404;
    return (
      <div className={`card ${styles.card}`}>
        <h1 className={styles.title}>{notFound ? "Payment request not found" : "Could not load the request"}</h1>
        {notFound ? <p className="muted">It may have been cancelled or the link is wrong.</p> : <ErrorState error={error} />}
      </div>
    );
  }
  if (!data) {
    return (
      <div className={`card ${styles.card}`} aria-busy="true">
        <Skeleton width="40%" height={14} />
        <Skeleton width="70%" height={40} />
        <div className={styles.qrRow}>
          <Skeleton width={220} height={220} />
        </div>
        <Skeleton height={48} />
      </div>
    );
  }

  const live = LIVE_STATUSES.has(data.status);
  return (
    <div className={`card ${styles.card}`}>
      {data.simulated ? (
        <div className="alert alert-demo" role="note">
          Demo payment request — no real funds are involved and nothing should be sent.
        </div>
      ) : null}

      <div className={styles.header}>
        <div>
          <p className="muted">{data.merchant_name ? `Pay ${data.merchant_name}` : "Payment request"}</p>
          <h1 className={`${styles.amount} tabular`}>{formatCrypto(data.amount_display, data.symbol, data.decimals)}</h1>
          <p className="muted">on {data.network_name}</p>
        </div>
        <StatusBadge status={data.status} />
      </div>

      {data.memo ? <p className={styles.memo}>“{data.memo}”</p> : null}

      {live && !data.simulated ? (
        <>
          <div className={styles.qrRow}>
            <QrCode value={data.payment_link} label={`QR code to pay ${data.amount_display} ${data.symbol}`} />
          </div>
          <div className={styles.field}>
            <span className="muted">Send exactly</span>
            <div className={styles.copyRow}>
              <span className="mono">
                {data.amount_display} {data.symbol}
              </span>
              <CopyButton value={data.amount_display} label="Copy amount" />
            </div>
          </div>
          <div className={styles.field}>
            <span className="muted">To this {data.network_name} address</span>
            <div className={styles.copyRow}>
              <span className="mono">{data.receive_address}</span>
              <CopyButton value={data.receive_address} label="Copy address" />
            </div>
          </div>
          <div className="alert alert-warning">
            Only send {data.symbol} on <strong>{data.network_name}</strong>. Funds sent on another network can be lost.
          </div>
          <p className="muted" style={{ fontSize: 14 }}>
            {data.status === "open" ? `Expires in ${timeUntil(data.expires_at, now)}. ` : null}
            Paying with the MONVEX app is noticed automatically. With any other wallet, enter the transaction hash below.
          </p>
          <SubmitPayment
            verifying={data.status === "pending_verification"}
            onSubmit={async (hash) => {
              const next = await api.submitPayment(id, hash);
              setData(next);
              return next.status !== "open";
            }}
          />
        </>
      ) : null}

      {data.status === "paid" ? (
        <div className="alert" role="status">
          Payment confirmed on chain.{" "}
          {data.explorer_url ? (
            <a href={data.explorer_url} target="_blank" rel="noopener noreferrer" style={{ color: "var(--accent)" }}>
              View on explorer
            </a>
          ) : null}
        </div>
      ) : null}
      {data.status === "expired" || data.status === "cancelled" ? (
        <p className="muted">This request can no longer be paid. Ask the recipient for a new one.</p>
      ) : null}
    </div>
  );
}
