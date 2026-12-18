"use client";

import { useMutation, useQueries, useQuery, useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { useMemo, useState, type FormEvent } from "react";

import { useApp } from "@/components/providers";
import { CopyButton, EmptyState, ErrorState, PageHeader, Skeleton, SkeletonRows, StatusBadge, errorMessage } from "@/components/ui";
import type { Asset, Wallet } from "@/lib/api/types";
import { formatCrypto, formatFiat, shortAddress } from "@/lib/format";

import styles from "./dashboard.module.css";

export default function OverviewPage() {
  const { api, mode, user } = useApp();
  const fiat = (user?.fiat_currency ?? "USD").toUpperCase();

  const wallets = useQuery({ queryKey: ["wallets", mode], queryFn: api.wallets });
  const assets = useQuery({ queryKey: ["assets", mode], queryFn: api.assets, staleTime: 3_600_000 });
  const networks = useQuery({ queryKey: ["networks"], queryFn: api.networks, staleTime: 3_600_000 });
  const prices = useQuery({ queryKey: ["prices", mode], queryFn: api.prices, refetchInterval: 60_000 });
  const recent = useQuery({ queryKey: ["requests", mode, "recent"], queryFn: () => api.paymentRequests(null) });

  const addresses = useMemo(
    () => (wallets.data ?? []).flatMap((w) => w.addresses.map((a) => ({ ...a, wallet: w.label }))),
    [wallets.data],
  );
  const balances = useQueries({
    queries: addresses.map((a) => ({
      queryKey: ["balance", mode, a.network_id, a.address],
      queryFn: () => api.balances(a.network_id, a.address),
      enabled: mode !== "DEMO",
      refetchInterval: 60_000,
    })),
  });

  const priceOf = useMemo(() => {
    const byCoin = new Map((prices.data?.assets ?? []).map((p) => [p.coingecko_id, p.prices[fiat.toLowerCase()]]));
    const byAsset = new Map<string, number>();
    for (const asset of assets.data ?? []) {
      const price = asset.coingecko_id ? byCoin.get(asset.coingecko_id) : undefined;
      if (price !== undefined) byAsset.set(asset.id, Number(price));
    }
    return byAsset;
  }, [prices.data, assets.data, fiat]);

  const holdings = useMemo(() => {
    const totals = new Map<string, { symbol: string; amount: number; display: string[] }>();
    for (const q of balances) {
      for (const b of q.data?.balances ?? []) {
        if (!b.balance_display) continue;
        const entry = totals.get(b.asset_id) ?? { symbol: b.symbol, amount: 0, display: [] };
        entry.amount += Number(b.balance_display);
        totals.set(b.asset_id, entry);
      }
    }
    return totals;
  }, [balances]);

  const total = [...holdings.entries()].reduce((sum, [id, h]) => sum + h.amount * (priceOf.get(id) ?? 0), 0);
  const balancesLoading = balances.some((q) => q.isLoading);
  const networkName = (id: string) => networks.data?.find((n) => n.id === id)?.name ?? id;

  return (
    <>
      <PageHeader
        title="Overview"
        description="Watch-only view of the public addresses registered to your account. Keys stay on your phone."
      />

      <section className={styles.hero}>
        <div className="card">
          <p className="muted">Total value of registered addresses</p>
          {mode === "DEMO" ? (
            <p className={styles.heroNote}>
              Demo balances live on the mobile app&apos;s simulated ledger. Switch to Testnet to see on-chain balances.
            </p>
          ) : wallets.isLoading || balancesLoading || prices.isLoading ? (
            <Skeleton width={220} height={44} />
          ) : (
            <p className={`${styles.total} tabular`}>{formatFiat(total, fiat)}</p>
          )}
          {prices.data ? (
            <p className="muted" style={{ fontSize: 13, marginTop: 8 }}>
              Prices: {prices.data.synthetic ? "synthetic demo prices" : prices.data.source} ·{" "}
              {new Date(prices.data.as_of).toLocaleTimeString()}
            </p>
          ) : prices.isError ? (
            <p className="muted" style={{ fontSize: 13, marginTop: 8 }}>
              Prices unavailable right now — balances are still shown in coins.
            </p>
          ) : null}
        </div>
        <div className={`card ${styles.quick}`}>
          <Link href="/app/payment-requests/" className="btn btn-primary">
            New payment request
          </Link>
          <Link href="/app/transactions/" className="btn btn-secondary">
            Transactions
          </Link>
        </div>
      </section>

      {mode !== "DEMO" ? (
        <section className="card" aria-labelledby="holdings-title" style={{ marginTop: 20 }}>
          <h2 id="holdings-title" className={styles.cardTitle}>
            Holdings
          </h2>
          {wallets.isLoading || balancesLoading ? (
            <SkeletonRows rows={3} />
          ) : holdings.size === 0 ? (
            <EmptyState title="No balances yet">Register an address below or from the MONVEX app.</EmptyState>
          ) : (
            <ul className="list">
              {[...holdings.entries()].map(([id, h]) => {
                const price = priceOf.get(id);
                return (
                  <li key={id} className="row">
                    <strong>{(assets.data ?? []).find((a: Asset) => a.id === id)?.name ?? h.symbol}</strong>
                    <span className="tabular" style={{ textAlign: "right" }}>
                      {formatCrypto(String(h.amount), h.symbol, 6)}
                      <br />
                      <span className="muted">{price !== undefined ? formatFiat(h.amount * price, fiat) : "—"}</span>
                    </span>
                  </li>
                );
              })}
            </ul>
          )}
        </section>
      ) : null}

      <section className="card" aria-labelledby="addresses-title" style={{ marginTop: 20 }}>
        <h2 id="addresses-title" className={styles.cardTitle}>
          Registered addresses
        </h2>
        {wallets.isError ? (
          <ErrorState error={wallets.error} onRetry={() => void wallets.refetch()} />
        ) : wallets.isLoading ? (
          <SkeletonRows rows={2} />
        ) : addresses.length === 0 ? (
          <EmptyState title="No addresses registered">
            The MONVEX app registers your public addresses with a signed proof. You can also add a watch-only address.
          </EmptyState>
        ) : (
          <ul className="list">
            {addresses.map((a, i) => (
              <li key={a.id} className="row">
                <div style={{ minWidth: 0 }}>
                  <p>
                    <strong>{a.wallet}</strong> · <span className="muted">{networkName(a.network_id)}</span>
                  </p>
                  <p className="mono muted" title={a.address}>
                    {shortAddress(a.address, 10, 8)}
                  </p>
                  {balances[i]?.data ? (
                    <p className="tabular" style={{ fontSize: 14, marginTop: 4 }}>
                      {balances[i].data.balances
                        .map((b) => (b.balance_display !== null ? formatCrypto(b.balance_display, b.symbol, 6) : `${b.symbol}: unavailable`))
                        .join(" · ")}
                    </p>
                  ) : null}
                </div>
                <div style={{ display: "flex", gap: 8, alignItems: "center", flexWrap: "wrap", justifyContent: "flex-end" }}>
                  <span className={`badge ${a.verified ? "badge-success" : ""}`}>{a.verified ? "Ownership proven" : "Watch-only"}</span>
                  <CopyButton value={a.address} />
                </div>
              </li>
            ))}
          </ul>
        )}
        <AddWatchAddress wallets={wallets.data ?? []} networks={(networks.data ?? []).map((n) => ({ id: n.id, name: n.name }))} />
      </section>

      <section className="card" aria-labelledby="recent-title" style={{ marginTop: 20 }}>
        <h2 id="recent-title" className={styles.cardTitle}>
          Recent payment requests
        </h2>
        {recent.isLoading ? (
          <SkeletonRows rows={3} />
        ) : recent.isError ? (
          <ErrorState error={recent.error} onRetry={() => void recent.refetch()} />
        ) : (recent.data?.items.length ?? 0) === 0 ? (
          <EmptyState title="No payment requests yet" />
        ) : (
          <ul className="list">
            {recent.data?.items.slice(0, 5).map((pr) => (
              <li key={pr.id} className="row">
                <div>
                  <p className="tabular">{formatCrypto(pr.amount_display, pr.symbol)}</p>
                  <p className="muted" style={{ fontSize: 14 }}>
                    {pr.memo || pr.public_id}
                  </p>
                </div>
                <StatusBadge status={pr.status} />
              </li>
            ))}
          </ul>
        )}
      </section>
    </>
  );
}

function AddWatchAddress({ wallets, networks }: { wallets: Wallet[]; networks: { id: string; name: string }[] }) {
  const { api, mode } = useApp();
  const queryClient = useQueryClient();
  const [open, setOpen] = useState(false);
  const [network, setNetwork] = useState("");
  const [address, setAddress] = useState("");
  const [label, setLabel] = useState("Watch-only");

  const add = useMutation({
    mutationFn: async () => {
      const target = wallets.find((w) => w.label === label.trim());
      const entry = { network_id: network || networks[0]?.id || "", address: address.trim() };
      if (target) return api.addAddress(target.id, entry);
      return api.createWallet(label.trim() || "Watch-only", [entry]);
    },
    onSuccess: async () => {
      setAddress("");
      setOpen(false);
      await queryClient.invalidateQueries({ queryKey: ["wallets", mode] });
    },
  });

  if (!open) {
    return (
      <button type="button" className="btn btn-secondary btn-sm" style={{ marginTop: 16 }} onClick={() => setOpen(true)}>
        Add watch-only address
      </button>
    );
  }
  return (
    <form
      className={styles.inlineForm}
      onSubmit={(e: FormEvent) => {
        e.preventDefault();
        add.mutate();
      }}
    >
      <div className="field">
        <label htmlFor="wl-label">Wallet label</label>
        <input id="wl-label" className="input" value={label} maxLength={40} onChange={(e) => setLabel(e.target.value)} />
      </div>
      <div className="field">
        <label htmlFor="wl-network">Network</label>
        <select id="wl-network" className="select" value={network || networks[0]?.id || ""} onChange={(e) => setNetwork(e.target.value)}>
          {networks.map((n) => (
            <option key={n.id} value={n.id}>
              {n.name}
            </option>
          ))}
        </select>
      </div>
      <div className="field" style={{ gridColumn: "1 / -1" }}>
        <label htmlFor="wl-address">Public address</label>
        <input id="wl-address" className="input mono" value={address} spellCheck={false} autoComplete="off" onChange={(e) => setAddress(e.target.value)} />
        <span className="field-hint">Only a public address. Never paste a recovery phrase or private key anywhere.</span>
      </div>
      {add.isError ? (
        <p className="field-error" role="alert" style={{ gridColumn: "1 / -1" }}>
          {errorMessage(add.error)}
        </p>
      ) : null}
      <div style={{ display: "flex", gap: 8, gridColumn: "1 / -1" }}>
        <button type="submit" className="btn btn-primary btn-sm" disabled={add.isPending || !address.trim()}>
          {add.isPending ? "Adding…" : "Add address"}
        </button>
        <button type="button" className="btn btn-ghost btn-sm" onClick={() => setOpen(false)}>
          Cancel
        </button>
      </div>
    </form>
  );
}
