"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState, type FormEvent } from "react";

import { ConfirmButton } from "@/components/confirm-button";
import { useApp } from "@/components/providers";
import { CopyButton, EmptyState, ErrorState, PageHeader, SkeletonRows, errorMessage } from "@/components/ui";
import { ApiError } from "@/lib/api/client";
import type { ApiKeyCreated, Merchant } from "@/lib/api/types";
import { formatDateTime } from "@/lib/format";

import styles from "../dashboard.module.css";

export default function MerchantPage() {
  const { api } = useApp();
  const merchant = useQuery({
    queryKey: ["merchant"],
    queryFn: api.merchant,
    retry: (count, err) => !(err instanceof ApiError && err.status === 404) && count < 2,
  });
  const missing = merchant.error instanceof ApiError && merchant.error.status === 404;

  return (
    <>
      <PageHeader
        title="Merchant"
        description="Accept crypto payments from your website or point of sale. Funds go straight to your own wallet."
      />
      {merchant.isLoading ? (
        <SkeletonRows rows={2} height={120} />
      ) : missing ? (
        <MerchantForm />
      ) : merchant.isError ? (
        <ErrorState error={merchant.error} onRetry={() => void merchant.refetch()} />
      ) : merchant.data ? (
        <>
          <MerchantForm current={merchant.data} />
          <ApiKeys />
          <Integration />
        </>
      ) : null}
    </>
  );
}

function MerchantForm({ current }: { current?: Merchant }) {
  const { api } = useApp();
  const queryClient = useQueryClient();
  const [name, setName] = useState(current?.name ?? "");
  const [website, setWebsite] = useState(current?.website ?? "");
  const [email, setEmail] = useState(current?.support_email ?? "");
  const save = useMutation({
    mutationFn: () => {
      const body = { name: name.trim(), website: website.trim() || null, support_email: email.trim() || null };
      return current ? api.updateMerchant(body) : api.createMerchant(body);
    },
    onSuccess: (m) => queryClient.setQueryData(["merchant"], m),
  });

  return (
    <form
      className="card"
      onSubmit={(e: FormEvent) => {
        e.preventDefault();
        save.mutate();
      }}
    >
      <h2 className={styles.cardTitle} style={{ marginBottom: 16 }}>
        {current ? "Business profile" : "Set up your merchant profile"}
      </h2>
      <div className={styles.formGrid}>
        <div className="field">
          <label htmlFor="m-name">Business name (shown to payers)</label>
          <input id="m-name" className="input" required maxLength={80} value={name} onChange={(e) => setName(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="m-site">Website</label>
          <input id="m-site" className="input" type="url" placeholder="https://" value={website} onChange={(e) => setWebsite(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="m-email">Support e-mail</label>
          <input id="m-email" className="input" type="email" value={email} onChange={(e) => setEmail(e.target.value)} />
        </div>
      </div>
      {save.isError ? (
        <p className="field-error" role="alert" style={{ marginTop: 12 }}>
          {errorMessage(save.error)}
        </p>
      ) : null}
      {save.isSuccess ? (
        <p className="muted" role="status" style={{ marginTop: 12 }}>
          Saved.
        </p>
      ) : null}
      <button type="submit" className="btn btn-primary" style={{ marginTop: 16 }} disabled={save.isPending || !name.trim()}>
        {current ? "Save changes" : "Create merchant profile"}
      </button>
    </form>
  );
}

function ApiKeys() {
  const { api } = useApp();
  const queryClient = useQueryClient();
  const keys = useQuery({ queryKey: ["api-keys"], queryFn: api.apiKeys });
  const [label, setLabel] = useState("");
  const [secret, setSecret] = useState<ApiKeyCreated | null>(null);
  const refresh = () => queryClient.invalidateQueries({ queryKey: ["api-keys"] });
  const create = useMutation({
    mutationFn: () => api.createApiKey(label.trim() || "Server"),
    onSuccess: async (k) => {
      setSecret(k);
      setLabel("");
      await refresh();
    },
  });
  const revoke = useMutation({ mutationFn: (id: string) => api.revokeApiKey(id), onSuccess: refresh });

  return (
    <section className="card" style={{ marginTop: 20 }} aria-labelledby="keys-title">
      <h2 id="keys-title" className={styles.cardTitle}>
        API keys
      </h2>
      <p className="muted" style={{ fontSize: 14 }}>
        Use keys only on your server. Never put them in a website, app or repository.
      </p>
      {secret ? (
        <div className="alert alert-warning" style={{ marginTop: 16, display: "grid", gap: 10 }} role="status">
          <strong>Copy this key now — it will not be shown again.</strong>
          <span className="mono">{secret.secret}</span>
          <div style={{ display: "flex", gap: 8 }}>
            <CopyButton value={secret.secret} label="Copy key" />
            <button type="button" className="btn btn-ghost btn-sm" onClick={() => setSecret(null)}>
              I stored it
            </button>
          </div>
        </div>
      ) : null}
      {keys.isLoading ? (
        <SkeletonRows rows={2} />
      ) : keys.isError ? (
        <ErrorState error={keys.error} />
      ) : (keys.data ?? []).length === 0 ? (
        <EmptyState title="No API keys yet" />
      ) : (
        <ul className="list" style={{ marginTop: 8 }}>
          {keys.data?.map((k) => (
            <li key={k.id} className="row">
              <div>
                <p>
                  <strong>{k.label}</strong> <span className="mono muted">{k.prefix}…</span>
                </p>
                <p className="muted" style={{ fontSize: 13 }}>
                  Created {formatDateTime(k.created_at)}
                  {k.last_used_at ? ` · last used ${formatDateTime(k.last_used_at)}` : " · never used"}
                </p>
              </div>
              {k.revoked_at ? (
                <span className="badge badge-danger">Revoked</span>
              ) : (
                <ConfirmButton
                  label="Revoke"
                  title={`Revoke “${k.label}”?`}
                  confirmLabel="Revoke key"
                  disabled={revoke.isPending}
                  onConfirm={() => revoke.mutate(k.id)}
                >
                  Servers that use this key stop working at once. A revoked key cannot be restored.
                </ConfirmButton>
              )}
            </li>
          ))}
        </ul>
      )}
      <form
        style={{ display: "flex", gap: 8, marginTop: 16, flexWrap: "wrap" }}
        onSubmit={(e: FormEvent) => {
          e.preventDefault();
          create.mutate();
        }}
      >
        <label htmlFor="key-label" className="visually-hidden">
          Key label
        </label>
        <input id="key-label" className="input" style={{ maxWidth: 260 }} placeholder="Label, e.g. Shop server" maxLength={40} value={label} onChange={(e) => setLabel(e.target.value)} />
        <button type="submit" className="btn btn-secondary" disabled={create.isPending}>
          Create key
        </button>
      </form>
      {create.isError || revoke.isError ? (
        <p className="field-error" role="alert">
          {errorMessage(create.error ?? revoke.error)}
        </p>
      ) : null}
    </section>
  );
}

function Integration() {
  return (
    <section className="card" style={{ marginTop: 20 }} aria-labelledby="int-title">
      <h2 id="int-title" className={styles.cardTitle}>
        Server integration
      </h2>
      <p className="muted" style={{ fontSize: 14, marginBottom: 12 }}>
        Create a request from your backend, send the customer to the returned payment page, and poll its status. A
        request becomes <code>paid</code> only after on-chain confirmation.
      </p>
      <pre className="mono" style={{ background: "var(--surface-2)", padding: 16, borderRadius: 12, overflowX: "auto", whiteSpace: "pre", wordBreak: "normal" }}>
        {`curl -X POST "$MONVEX_API/merchant-api/payment-requests" \\
  -H "X-API-Key: $MONVEX_MERCHANT_KEY" \\
  -H "X-App-Mode: TESTNET" \\
  -H "Idempotency-Key: order-1001" \\
  -H "Content-Type: application/json" \\
  -d '{"asset_id":"usdt-nile","receive_address":"T...","amount":"9.99","external_reference":"1001"}'`}
      </pre>
    </section>
  );
}
