"use client";

import { useInfiniteQuery, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState, type FormEvent } from "react";

import { useApp } from "@/components/providers";
import { ConfirmButton } from "@/components/confirm-button";
import { QrCode } from "@/components/qr-code";
import { CopyButton, EmptyState, ErrorState, PageHeader, SkeletonRows, StatusBadge, errorMessage } from "@/components/ui";
import { newIdempotencyKey } from "@/lib/api/client";
import type { PaymentRequest } from "@/lib/api/types";
import { formatCrypto, formatDateTime, timeUntil, validateAmount } from "@/lib/format";
import { payUrl } from "@/lib/links";

import styles from "../dashboard.module.css";

const EXPIRY_OPTIONS = [
  { label: "15 minutes", seconds: 900 },
  { label: "1 hour", seconds: 3600 },
  { label: "24 hours", seconds: 86_400 },
  { label: "7 days", seconds: 604_800 },
];

const AMOUNT_ERRORS: Record<string, string> = {
  empty: "Enter an amount.",
  format: "Use digits and an optional decimal point, e.g. 25.50.",
  precision: "Too many decimal places for this asset.",
  zero: "The amount must be greater than zero.",
};

export default function PaymentRequestsPage() {
  const { api, mode } = useApp();
  const [created, setCreated] = useState<PaymentRequest | null>(null);
  const list = useInfiniteQuery({
    queryKey: ["requests", mode],
    queryFn: ({ pageParam }) => api.paymentRequests(pageParam),
    initialPageParam: null as string | null,
    getNextPageParam: (last) => last.next_cursor ?? null,
  });
  const items = list.data?.pages.flatMap((p) => p.items) ?? [];

  return (
    <>
      <PageHeader
        title="Payment requests"
        description="Ask for an exact amount. The request is marked paid only after the transfer is confirmed on chain."
      />
      <CreateRequestForm onCreated={setCreated} />
      {created ? <CreatedRequest request={created} onDismiss={() => setCreated(null)} /> : null}

      <section className="card" style={{ marginTop: 20 }} aria-labelledby="pr-list-title">
        <h2 id="pr-list-title" className={styles.cardTitle}>
          Your requests
        </h2>
        {list.isLoading ? (
          <SkeletonRows rows={4} />
        ) : list.isError ? (
          <ErrorState error={list.error} onRetry={() => void list.refetch()} />
        ) : items.length === 0 ? (
          <EmptyState title="No payment requests yet" />
        ) : (
          <ul className="list">
            {items.map((pr) => (
              <RequestRow key={pr.id} request={pr} />
            ))}
          </ul>
        )}
        {list.hasNextPage ? (
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => void list.fetchNextPage()}>
            Load more
          </button>
        ) : null}
      </section>
    </>
  );
}

function CreateRequestForm({ onCreated }: { onCreated: (pr: PaymentRequest) => void }) {
  const { api, mode } = useApp();
  const queryClient = useQueryClient();
  const assets = useQuery({ queryKey: ["assets", mode], queryFn: api.assets, staleTime: 3_600_000 });
  const wallets = useQuery({ queryKey: ["wallets", mode], queryFn: api.wallets });
  const networkName = useNetworkName();
  const usable = useMemo(() => (assets.data ?? []).filter((a) => mode === "DEMO" || !a.demo_only), [assets.data, mode]);

  const [assetId, setAssetId] = useState("");
  const [amount, setAmount] = useState("");
  const [address, setAddress] = useState("");
  const [memo, setMemo] = useState("");
  const [expiry, setExpiry] = useState(3600);
  const [touched, setTouched] = useState(false);
  // One key per filled-in form: a double click or a retry after a timeout cannot create two requests.
  const [idemKey, setIdemKey] = useState(newIdempotencyKey);

  const asset = usable.find((a) => a.id === assetId) ?? usable[0];
  const ownAddresses = (wallets.data ?? []).flatMap((w) => w.addresses).filter((a) => a.network_id === asset?.network_id);
  const amountError = asset ? validateAmount(amount, asset.decimals) : null;
  const receiveTo = address.trim() || ownAddresses[0]?.address || "";

  const create = useMutation({
    mutationFn: () =>
      api.createPaymentRequest(
        {
          asset_id: asset?.id ?? "",
          amount: amount.trim(),
          receive_address: receiveTo,
          memo: memo.trim() || null,
          expires_in_seconds: expiry,
        },
        idemKey,
      ),
    onSuccess: async (pr) => {
      onCreated(pr);
      setAmount("");
      setMemo("");
      setTouched(false);
      setIdemKey(newIdempotencyKey());
      await queryClient.invalidateQueries({ queryKey: ["requests", mode] });
    },
  });

  function submit(e: FormEvent) {
    e.preventDefault();
    setTouched(true);
    if (!amountError && receiveTo) create.mutate();
  }

  if (assets.isLoading) return <SkeletonRows rows={2} height={120} />;
  return (
    <form className="card" onSubmit={submit} noValidate aria-labelledby="pr-new-title">
      <h2 id="pr-new-title" className={styles.cardTitle} style={{ marginBottom: 16 }}>
        New request
      </h2>
      <div className={styles.formGrid}>
        <div className="field">
          <label htmlFor="pr-asset">Asset and network</label>
          <select id="pr-asset" className="select" value={asset?.id ?? ""} onChange={(e) => { setAssetId(e.target.value); setAddress(""); }}>
            {usable.map((a) => (
              <option key={a.id} value={a.id}>
                {a.symbol} · {networkName(a.network_id)}
              </option>
            ))}
          </select>
        </div>
        <div className="field">
          <label htmlFor="pr-amount">Amount{asset ? ` (${asset.symbol})` : ""}</label>
          <input
            id="pr-amount"
            className="input tabular"
            inputMode="decimal"
            autoComplete="off"
            value={amount}
            onChange={(e) => setAmount(e.target.value.replace(",", "."))}
            onBlur={() => amount && setTouched(true)}
            aria-invalid={touched && amountError ? true : undefined}
            aria-describedby="pr-amount-error"
          />
          <span id="pr-amount-error" className="field-error" aria-live="polite">
            {touched && amountError ? AMOUNT_ERRORS[amountError] : ""}
          </span>
        </div>
        <div className={`field ${styles.full}`}>
          <label htmlFor="pr-address">Receive to</label>
          {ownAddresses.length > 0 && !address ? (
            <select id="pr-address" className="select mono" onChange={(e) => setAddress(e.target.value)} value={ownAddresses[0]?.address}>
              {ownAddresses.map((a) => (
                <option key={a.id} value={a.address}>
                  {a.address}
                </option>
              ))}
            </select>
          ) : (
            <input
              id="pr-address"
              className="input mono"
              spellCheck={false}
              autoComplete="off"
              value={address}
              placeholder={asset ? `Your ${networkName(asset.network_id)} address` : ""}
              onChange={(e) => setAddress(e.target.value)}
              aria-invalid={touched && !receiveTo ? true : undefined}
              aria-describedby="pr-address-hint"
            />
          )}
          <span id="pr-address-hint" className={touched && !receiveTo ? "field-error" : "field-hint"} aria-live="polite">
            {touched && !receiveTo
              ? "Enter the address that should receive the payment."
              : "The server checks that the address is valid for the selected network."}
          </span>
        </div>
        <div className="field">
          <label htmlFor="pr-memo">Note for the payer (optional)</label>
          <input id="pr-memo" className="input" maxLength={140} value={memo} onChange={(e) => setMemo(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="pr-expiry">Expires after</label>
          <select id="pr-expiry" className="select" value={expiry} onChange={(e) => setExpiry(Number(e.target.value))}>
            {EXPIRY_OPTIONS.map((o) => (
              <option key={o.seconds} value={o.seconds}>
                {o.label}
              </option>
            ))}
          </select>
        </div>
      </div>
      {create.isError ? (
        <p className="field-error" role="alert" style={{ marginTop: 14 }}>
          {errorMessage(create.error)}
        </p>
      ) : null}
      <button type="submit" className="btn btn-primary" style={{ marginTop: 18 }} disabled={create.isPending}>
        {create.isPending ? "Creating…" : mode === "DEMO" ? "Create demo request" : "Create request"}
      </button>
    </form>
  );
}

function CreatedRequest({ request, onDismiss }: { request: PaymentRequest; onDismiss: () => void }) {
  const link = payUrl(request.public_id);
  return (
    <section className="card enter" style={{ marginTop: 20, display: "flex", gap: 24, flexWrap: "wrap", alignItems: "center" }} aria-live="polite">
      <QrCode value={request.payment_link} size={180} label={`QR code for ${request.amount_display} ${request.symbol}`} />
      <div style={{ flex: "1 1 280px", display: "grid", gap: 10 }}>
        <p className="muted">Request created{request.simulated ? " (demo)" : ""}</p>
        <p className="tabular" style={{ fontSize: 26, fontWeight: 700 }}>
          {formatCrypto(request.amount_display, request.symbol)}
        </p>
        <p className="mono muted">{link}</p>
        <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
          <CopyButton value={link} label="Copy payment page link" />
          <CopyButton value={request.payment_link} label="Copy wallet link" />
          <button type="button" className="btn btn-ghost btn-sm" onClick={onDismiss}>
            Done
          </button>
        </div>
      </div>
    </section>
  );
}

function useNetworkName() {
  const { api } = useApp();
  const networks = useQuery({ queryKey: ["networks"], queryFn: api.networks, staleTime: 3_600_000 });
  return (id: string) => networks.data?.find((n) => n.id === id)?.name ?? id;
}

function RequestRow({ request }: { request: PaymentRequest }) {
  const { api, mode } = useApp();
  const networkName = useNetworkName();
  const queryClient = useQueryClient();
  const refresh = () => queryClient.invalidateQueries({ queryKey: ["requests", mode] });
  const cancel = useMutation({ mutationFn: () => api.cancelPaymentRequest(request.id), onSuccess: refresh });
  const verify = useMutation({ mutationFn: () => api.verifyPaymentRequest(request.id), onSuccess: refresh });
  const live = request.status === "open" || request.status === "pending_verification";

  return (
    <li className="row" style={{ alignItems: "flex-start" }}>
      <div style={{ minWidth: 0, display: "grid", gap: 4 }}>
        <p className="tabular">
          <strong>{formatCrypto(request.amount_display, request.symbol)}</strong>{" "}
          <span className="muted">· {networkName(request.network_id)}</span>
        </p>
        <p className="muted" style={{ fontSize: 14 }}>
          {request.memo ? `${request.memo} · ` : ""}
          {live ? `expires in ${timeUntil(request.expires_at)}` : formatDateTime(request.created_at)}
        </p>
        {cancel.isError || verify.isError ? (
          <p className="field-error">{errorMessage(cancel.error ?? verify.error)}</p>
        ) : null}
      </div>
      <div style={{ display: "flex", gap: 8, alignItems: "center", flexWrap: "wrap", justifyContent: "flex-end" }}>
        <StatusBadge status={request.status} />
        <CopyButton value={payUrl(request.public_id)} label="Copy link" />
        {request.status === "pending_verification" ? (
          <button type="button" className="btn btn-secondary btn-sm" disabled={verify.isPending} onClick={() => verify.mutate()}>
            {verify.isPending ? "Checking…" : "Check now"}
          </button>
        ) : null}
        {request.status === "open" ? (
          <ConfirmButton
            label="Cancel"
            title="Cancel this payment request?"
            confirmLabel="Cancel request"
            disabled={cancel.isPending}
            onConfirm={() => cancel.mutate()}
          >
            Nobody can pay it any more, and it cannot be reopened. If someone has already sent the coins, they still arrive
            at your address, but the request will not be marked as paid.
          </ConfirmButton>
        ) : null}
      </div>
    </li>
  );
}
