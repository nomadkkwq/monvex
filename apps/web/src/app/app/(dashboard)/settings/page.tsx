"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useState, type FormEvent } from "react";

import { useApp } from "@/components/providers";
import { ErrorState, PageHeader, SkeletonRows, errorMessage } from "@/components/ui";
import type { NotificationPreferences } from "@/lib/api/types";
import { formatDateTime } from "@/lib/format";

import styles from "../dashboard.module.css";

const FIATS = ["USD", "EUR", "AED", "CNY", "KZT"] as const;
const LOCALES = [
  { id: "en", label: "English" },
  { id: "ru", label: "Русский" },
  { id: "zh", label: "中文" },
  { id: "ar", label: "العربية" },
] as const;

export default function SettingsPage() {
  return (
    <>
      <PageHeader title="Settings" description="Account, notifications and signed-in devices." />
      <div className="stack" style={{ gap: 20 }}>
        <Profile />
        <NotificationPrefs />
        <Sessions />
        <ChangePassword />
        <PlatformStatus />
        <DeleteAccount />
      </div>
    </>
  );
}

function Profile() {
  const { api, user, setUser } = useApp();
  const queryClient = useQueryClient();
  const [name, setName] = useState(user?.display_name ?? "");
  const [fiat, setFiat] = useState(user?.fiat_currency ?? "USD");
  const [locale, setLocale] = useState(user?.locale ?? "en");
  const save = useMutation({
    mutationFn: () => api.updateMe({ display_name: name.trim() || null, fiat_currency: fiat, locale }),
    onSuccess: async (u) => {
      setUser(u);
      await queryClient.invalidateQueries({ queryKey: ["prices"] });
    },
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
        Profile
      </h2>
      <div className={styles.formGrid}>
        <div className="field">
          <label htmlFor="s-email">E-mail</label>
          <input id="s-email" className="input" value={user?.email ?? ""} readOnly />
        </div>
        <div className="field">
          <label htmlFor="s-name">Display name</label>
          <input id="s-name" className="input" maxLength={80} value={name} onChange={(e) => setName(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="s-fiat">Display currency</label>
          <select id="s-fiat" className="select" value={fiat} onChange={(e) => setFiat(e.target.value)}>
            {FIATS.map((f) => (
              <option key={f}>{f}</option>
            ))}
          </select>
        </div>
        <div className="field">
          <label htmlFor="s-locale">Language (mobile app and e-mails)</label>
          <select id="s-locale" className="select" value={locale} onChange={(e) => setLocale(e.target.value)}>
            {LOCALES.map((l) => (
              <option key={l.id} value={l.id}>
                {l.label}
              </option>
            ))}
          </select>
        </div>
      </div>
      {save.isError ? <p className="field-error">{errorMessage(save.error)}</p> : null}
      {save.isSuccess ? <p className="muted" role="status">Saved.</p> : null}
      <button type="submit" className="btn btn-primary" style={{ marginTop: 16 }} disabled={save.isPending}>
        Save profile
      </button>
    </form>
  );
}

function NotificationPrefs() {
  const { api } = useApp();
  const queryClient = useQueryClient();
  const prefs = useQuery({ queryKey: ["notification-prefs"], queryFn: api.notificationPrefs });
  const save = useMutation({
    mutationFn: (next: NotificationPreferences) => api.setNotificationPrefs(next),
    onSuccess: (p) => queryClient.setQueryData(["notification-prefs"], p),
  });
  const rows: { key: keyof NotificationPreferences; label: string; locked?: boolean }[] = [
    { key: "transactions", label: "Transaction confirmations" },
    { key: "payment_requests", label: "Paid payment requests" },
    { key: "security", label: "Security alerts (always on)", locked: true },
    { key: "product_updates", label: "Product updates" },
  ];
  return (
    <section className="card" aria-labelledby="np-title">
      <h2 id="np-title" className={styles.cardTitle}>
        Notifications
      </h2>
      {prefs.isLoading ? (
        <SkeletonRows rows={4} height={28} />
      ) : prefs.isError ? (
        <ErrorState error={prefs.error} />
      ) : prefs.data ? (
        <ul className="list">
          {rows.map((r) => (
            <li key={r.key} className="row">
              <label htmlFor={`np-${r.key}`}>{r.label}</label>
              <input
                id={`np-${r.key}`}
                type="checkbox"
                style={{ width: 20, height: 20, accentColor: "var(--accent)" }}
                checked={r.locked ? true : prefs.data[r.key]}
                disabled={r.locked || save.isPending}
                onChange={(e) => prefs.data && save.mutate({ ...prefs.data, [r.key]: e.target.checked })}
              />
            </li>
          ))}
        </ul>
      ) : null}
      <p className="field-hint">In-app notifications only: push and e-mail delivery are not configured yet.</p>
    </section>
  );
}

function Sessions() {
  const { api } = useApp();
  const queryClient = useQueryClient();
  const sessions = useQuery({ queryKey: ["sessions"], queryFn: api.sessions });
  const revoke = useMutation({
    mutationFn: (id: string) => api.revokeSession(id),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["sessions"] }),
  });
  return (
    <section className="card" aria-labelledby="sess-title">
      <h2 id="sess-title" className={styles.cardTitle}>
        Signed-in devices
      </h2>
      {sessions.isLoading ? (
        <SkeletonRows rows={2} />
      ) : sessions.isError ? (
        <ErrorState error={sessions.error} />
      ) : (
        <ul className="list">
          {sessions.data?.map((s) => (
            <li key={s.id} className="row">
              <div>
                <p>
                  {s.device_name || s.platform || "Unknown device"}
                  {s.current ? <span className="badge badge-success" style={{ marginLeft: 8 }}>This browser</span> : null}
                </p>
                <p className="muted" style={{ fontSize: 13 }}>
                  Signed in {formatDateTime(s.created_at)}
                  {s.last_used_at ? ` · active ${formatDateTime(s.last_used_at)}` : ""}
                </p>
              </div>
              {!s.current ? (
                <button type="button" className="btn btn-danger btn-sm" disabled={revoke.isPending} onClick={() => revoke.mutate(s.id)}>
                  Sign out
                </button>
              ) : null}
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

function ChangePassword() {
  const { api } = useApp();
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  const change = useMutation({
    mutationFn: () => api.changePassword(current, next),
    onSuccess: () => {
      setCurrent("");
      setNext("");
    },
  });
  return (
    <form
      className="card"
      onSubmit={(e: FormEvent) => {
        e.preventDefault();
        change.mutate();
      }}
    >
      <h2 className={styles.cardTitle} style={{ marginBottom: 16 }}>
        Password
      </h2>
      <div className={styles.formGrid}>
        <div className="field">
          <label htmlFor="pw-current">Current password</label>
          <input id="pw-current" className="input" type="password" autoComplete="current-password" value={current} onChange={(e) => setCurrent(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="pw-new">New password</label>
          <input id="pw-new" className="input" type="password" autoComplete="new-password" minLength={12} value={next} onChange={(e) => setNext(e.target.value)} />
        </div>
      </div>
      {change.isError ? <p className="field-error">{errorMessage(change.error)}</p> : null}
      {change.isSuccess ? (
        <p className="muted" role="status">
          Password changed. Other devices were signed out.
        </p>
      ) : null}
      <button type="submit" className="btn btn-secondary" style={{ marginTop: 16 }} disabled={change.isPending || !current || next.length < 12}>
        Change password
      </button>
    </form>
  );
}

function PlatformStatus() {
  const { api, mode } = useApp();
  const integrations = useQuery({ queryKey: ["integrations", mode], queryFn: api.integrations, staleTime: 300_000 });
  return (
    <section className="card" aria-labelledby="ps-title">
      <h2 id="ps-title" className={styles.cardTitle}>
        Integration status ({mode === "DEMO" ? "Demo" : "Testnet"})
      </h2>
      {integrations.isLoading ? (
        <SkeletonRows rows={4} height={24} />
      ) : integrations.isError ? (
        <ErrorState error={integrations.error} />
      ) : (
        <ul className="list">
          {integrations.data?.map((i) => (
            <li key={i.id} className="row">
              <span>{i.name}</span>
              <span className={`badge ${i.status === "READY" ? "badge-success" : i.status === "DEMO" ? "badge-demo" : ""}`}>
                {i.status.replaceAll("_", " ").toLowerCase()}
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}

function DeleteAccount() {
  const { api, signOut } = useApp();
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const del = useMutation({ mutationFn: () => api.deleteAccount(password), onSuccess: () => signOut() });
  return (
    <form
      className="card"
      style={{ borderColor: "rgb(255 93 93 / 0.35)" }}
      onSubmit={(e: FormEvent) => {
        e.preventDefault();
        del.mutate();
      }}
    >
      <h2 className={styles.cardTitle}>Delete account</h2>
      <p className="muted" style={{ fontSize: 14, marginBottom: 16 }}>
        Closes your MONVEX account: your e-mail is anonymised and every device is signed out. Your wallet and funds
        stay on your phone and remain accessible with your recovery phrase.
      </p>
      <div className={styles.formGrid}>
        <div className="field">
          <label htmlFor="del-pw">Password</label>
          <input id="del-pw" className="input" type="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
        </div>
        <div className="field">
          <label htmlFor="del-confirm">Type DELETE to confirm</label>
          <input id="del-confirm" className="input" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
        </div>
      </div>
      {del.isError ? <p className="field-error">{errorMessage(del.error)}</p> : null}
      <button type="submit" className="btn btn-danger" style={{ marginTop: 16 }} disabled={del.isPending || confirm !== "DELETE" || !password}>
        Delete my account
      </button>
    </form>
  );
}
