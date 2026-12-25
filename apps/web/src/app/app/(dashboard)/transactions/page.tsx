"use client";

import { useInfiniteQuery, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";

import { useApp } from "@/components/providers";
import { EmptyState, ErrorState, PageHeader, SkeletonRows, StatusBadge, errorMessage } from "@/components/ui";
import type { Transaction } from "@/lib/api/types";
import { STATUS_LABEL, formatCrypto, formatDateTime, shortAddress } from "@/lib/format";

import styles from "../dashboard.module.css";

const FILTERS = ["", "pending", "confirmed", "failed", "dropped", "simulated"] as const;

export default function TransactionsPage() {
  const { api, mode } = useApp();
  const [status, setStatus] = useState<string>("");
  const [selected, setSelected] = useState<string | null>(null);

  const list = useInfiniteQuery({
    queryKey: ["transactions", mode, status],
    queryFn: ({ pageParam }) => api.transactions(pageParam, status || undefined),
    initialPageParam: null as string | null,
    getNextPageParam: (last) => last.next_cursor ?? null,
  });
  const items = list.data?.pages.flatMap((p) => p.items) ?? [];

  return (
    <>
      <PageHeader
        title="Transactions"
        description="Transactions reported by your MONVEX app. Confirmed means verified on chain by the server."
        actions={
          <div className="field" style={{ minWidth: 200 }}>
            <label htmlFor="tx-filter" className="visually-hidden">
              Filter by status
            </label>
            <select id="tx-filter" className="select" value={status} onChange={(e) => setStatus(e.target.value)}>
              {FILTERS.map((f) => (
                <option key={f} value={f}>
                  {f ? STATUS_LABEL[f] : "All statuses"}
                </option>
              ))}
            </select>
          </div>
        }
      />
      <div className="card">
        {list.isLoading ? (
          <SkeletonRows rows={6} />
        ) : list.isError ? (
          <ErrorState error={list.error} onRetry={() => void list.refetch()} />
        ) : items.length === 0 ? (
          <EmptyState title="No transactions">Transactions you send or receive with the MONVEX app appear here.</EmptyState>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th scope="col">Date</th>
                  <th scope="col">Asset</th>
                  <th scope="col">Amount</th>
                  <th scope="col">Counterparty</th>
                  <th scope="col">Status</th>
                  <th scope="col">
                    <span className="visually-hidden">Details</span>
                  </th>
                </tr>
              </thead>
              <tbody>
                {items.map((tx) => (
                  <tr key={tx.id}>
                    <td className="muted">{formatDateTime(tx.created_at)}</td>
                    <td>{tx.symbol}</td>
                    <td className="tabular">
                      {tx.direction === "in" ? "+" : tx.direction === "out" ? "−" : ""}
                      {formatCrypto(tx.amount_display, tx.symbol)}
                    </td>
                    <td className="mono">{shortAddress(tx.direction === "in" ? tx.from_address : tx.to_address)}</td>
                    <td>
                      <StatusBadge status={tx.status} />
                    </td>
                    <td>
                      <button type="button" className="btn btn-ghost btn-sm" onClick={() => setSelected(tx.id)}>
                        Details
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        {list.hasNextPage ? (
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            style={{ marginTop: 16 }}
            disabled={list.isFetchingNextPage}
            onClick={() => void list.fetchNextPage()}
          >
            {list.isFetchingNextPage ? "Loading…" : "Load more"}
          </button>
        ) : null}
      </div>
      {selected ? <TransactionDetail id={selected} onClose={() => setSelected(null)} /> : null}
    </>
  );
}

function TransactionDetail({ id, onClose }: { id: string; onClose: () => void }) {
  const { api, mode } = useApp();
  const queryClient = useQueryClient();
  const tx = useQuery({ queryKey: ["transaction", mode, id], queryFn: () => api.transaction(id) });
  const verify = useMutation({
    mutationFn: () => api.verifyTransaction(id),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ["transaction", mode, id] });
      await queryClient.invalidateQueries({ queryKey: ["transactions", mode] });
    },
  });

  return (
    <section className="card" style={{ marginTop: 20 }} aria-labelledby="tx-detail-title">
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 12 }}>
        <h2 id="tx-detail-title" className={styles.cardTitle}>
          Transaction details
        </h2>
        <button type="button" className="btn btn-ghost btn-sm" onClick={onClose}>
          Close
        </button>
      </div>
      {tx.isLoading ? (
        <SkeletonRows rows={5} height={20} />
      ) : tx.isError ? (
        <ErrorState error={tx.error} />
      ) : tx.data ? (
        <DetailBody tx={tx.data} verifying={verify.isPending} verifyError={verify.isError ? errorMessage(verify.error) : null} onVerify={() => verify.mutate()} />
      ) : null}
    </section>
  );
}

function DetailBody({
  tx,
  verifying,
  verifyError,
  onVerify,
}: {
  tx: Transaction;
  verifying: boolean;
  verifyError: string | null;
  onVerify: () => void;
}) {
  const canVerify = !tx.simulated && (tx.status === "pending" || tx.status === "dropped");
  return (
    <>
      {tx.simulated ? (
        <div className="alert alert-demo" style={{ marginBottom: 16 }}>
          Simulated demo transaction — it never touched a blockchain.
        </div>
      ) : null}
      <dl className={styles.detail}>
        <dt>Status</dt>
        <dd>
          <StatusBadge status={tx.status} />
          {tx.status_reason ? <span className="muted"> · {tx.status_reason.replaceAll("_", " ")}</span> : null}
        </dd>
        <dt>Amount</dt>
        <dd className="tabular">{formatCrypto(tx.amount_display, tx.symbol, tx.decimals)}</dd>
        <dt>From</dt>
        <dd className="mono">{tx.from_address}</dd>
        <dt>To</dt>
        <dd className="mono">{tx.to_address}</dd>
        <dt>Hash</dt>
        <dd className="mono">
          {tx.explorer_url ? (
            <a href={tx.explorer_url} target="_blank" rel="noopener noreferrer" style={{ color: "var(--accent)" }}>
              {tx.tx_hash}
            </a>
          ) : (
            tx.tx_hash
          )}
        </dd>
        {!tx.simulated ? (
          <>
            <dt>Confirmations</dt>
            <dd className="tabular">
              {tx.confirmations} / {tx.required_confirmations}
            </dd>
          </>
        ) : null}
        {tx.note ? (
          <>
            <dt>Note</dt>
            <dd>{tx.note}</dd>
          </>
        ) : null}
      </dl>
      {tx.events?.length ? (
        <>
          <h3 style={{ fontSize: 15, marginTop: 20 }}>History</h3>
          <ol className={styles.timeline}>
            {tx.events.map((ev, i) => (
              <li key={i}>
                <strong>{STATUS_LABEL[ev.to_status] ?? ev.to_status}</strong>{" "}
                <span className="muted">
                  · {formatDateTime(ev.created_at)} · {ev.source.replaceAll("_", " ")}
                </span>
              </li>
            ))}
          </ol>
        </>
      ) : null}
      {canVerify ? (
        <div style={{ marginTop: 20, display: "flex", gap: 12, alignItems: "center", flexWrap: "wrap" }}>
          <button type="button" className="btn btn-secondary btn-sm" onClick={onVerify} disabled={verifying}>
            {verifying ? "Checking the chain…" : "Check on chain now"}
          </button>
          {verifyError ? <span className="field-error">{verifyError}</span> : null}
        </div>
      ) : null}
    </>
  );
}
