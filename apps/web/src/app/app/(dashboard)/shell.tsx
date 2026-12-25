"use client";

import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, type ReactNode } from "react";

import { Icon, type IconName } from "@/components/icon";
import { Logo } from "@/components/logo";
import { useApp } from "@/components/providers";
import { SkeletonRows } from "@/components/ui";
import type { AppMode } from "@/lib/api/types";
import { WEB_MODES } from "@/lib/session";

import styles from "./shell.module.css";

const NAV: { href: string; label: string; icon: IconName }[] = [
  { href: "/app/", label: "Overview", icon: "overview" },
  { href: "/app/transactions/", label: "Transactions", icon: "transactions" },
  { href: "/app/payment-requests/", label: "Payment requests", icon: "request" },
  { href: "/app/merchant/", label: "Merchant", icon: "merchant" },
  { href: "/app/notifications/", label: "Notifications", icon: "bell" },
  { href: "/app/settings/", label: "Settings", icon: "settings" },
];

export function DashboardShell({ children }: { children: ReactNode }) {
  const { auth, user, mode, setMode, api, signOut, restore } = useApp();
  const router = useRouter();
  const pathname = usePathname();

  useEffect(() => {
    if (auth === "signed-out") router.replace("/app/login/");
  }, [auth, router]);

  const unread = useQuery({
    queryKey: ["unread", mode],
    queryFn: api.unreadCount,
    enabled: auth === "signed-in",
    refetchInterval: 60_000,
  });

  return (
    <div className={styles.layout}>
      <aside className={styles.sidebar}>
        <Link href="/" className={styles.brand}>
          <Logo />
          <span>MONVEX</span>
        </Link>
        <nav aria-label="Dashboard" className={styles.nav}>
          {NAV.map((item) => {
            const active = item.href === "/app/" ? pathname === "/app/" || pathname === "/app" : pathname.startsWith(item.href.slice(0, -1));
            return (
              <Link key={item.href} href={item.href} className={styles.navItem} aria-current={active ? "page" : undefined}>
                <span className={styles.navLabel}>
                  <Icon name={item.icon} />
                  {item.label}
                </span>
                {item.label === "Notifications" && (unread.data?.unread ?? 0) > 0 ? (
                  <span className={styles.count} aria-label={`${unread.data?.unread} unread`}>
                    {unread.data?.unread}
                  </span>
                ) : null}
              </Link>
            );
          })}
        </nav>
        <div className={styles.account}>
          {user ? <p className={styles.email}>{user.display_name || user.email}</p> : null}
          <button type="button" className="btn btn-ghost btn-sm" onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </aside>

      <div className={styles.main}>
        <header className={styles.topbar}>
          <div className={styles.modeSwitch} role="radiogroup" aria-label="Environment">
            {WEB_MODES.map((m: AppMode) => (
              <button
                key={m}
                type="button"
                role="radio"
                aria-checked={mode === m}
                className={styles.modeOption}
                onClick={() => setMode(m)}
              >
                {m === "TESTNET" ? "Testnet" : "Demo"}
              </button>
            ))}
          </div>
        </header>
        {mode === "DEMO" ? (
          <div className={`alert alert-demo ${styles.banner}`} role="note">
            Demo mode: balances, payments and swaps here are simulated and are not real financial operations.
          </div>
        ) : (
          <div className={`alert ${styles.banner}`} role="note">
            Testnet: real test networks (Sepolia, Nile, testnet4). Testnet coins have no monetary value.
          </div>
        )}
        <main id="main" className={styles.content}>
          {auth === "signed-in" ? (
            <div key={pathname} className="enter">
              {children}
            </div>
          ) : auth === "unavailable" ? (
            <div className="alert alert-danger" role="alert">
              <p>Cannot reach the MONVEX API. You are still signed in.</p>
              <button type="button" className="btn btn-secondary btn-sm" style={{ marginTop: 12 }} onClick={restore}>
                Try again
              </button>
            </div>
          ) : (
            <SkeletonRows rows={5} height={64} />
          )}
        </main>
      </div>
    </div>
  );
}
