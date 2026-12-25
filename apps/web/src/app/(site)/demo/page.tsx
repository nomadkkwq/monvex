import type { Metadata } from "next";
import Link from "next/link";

import styles from "../prose.module.css";

export const metadata: Metadata = {
  title: "Demo mode",
  description:
    "Try MONVEX with simulated balances: every demo screen is labelled and demo records are never mixed with real " +
    "testnet data.",
  alternates: { canonical: "/demo/" },
};

export default function DemoPage() {
  return (
    <article className={styles.prose}>
      <p className={styles.eyebrow}>Demo</p>
      <h1>Explore MONVEX without real funds</h1>
      <p className={styles.lead}>
        Demo mode runs every flow — send, receive, swap, buy and sell — on a simulated ledger. Balances, prices and
        transactions in demo mode are artificial and always labelled as such.
      </p>

      <div className="alert alert-demo">
        Nothing in demo mode is a real financial operation. Demo records live in their own space on the server and
        can never be shown as confirmed or paid.
      </div>

      <h2>In the web dashboard</h2>
      <p>
        Sign in and switch the mode selector in the top bar to <strong>Demo</strong>. Payment requests created in demo
        mode can be &quot;paid&quot; instantly and show as <em>Paid (demo simulation)</em>.
      </p>
      <p>
        <Link prefetch={false} href="/app/" className="btn btn-primary">
          Open the dashboard
        </Link>
      </p>

      <h2>On the phone</h2>
      <p>
        In the MONVEX mobile app, choose <strong>Settings → Environment → Demo</strong>. Every demo screen carries a
        demo label. The demo ledger simulates swaps with a 0.5% fee and card purchases with a 2.5% fee and
        $20–$2,000 limits.
      </p>

      <h2>Two-phone presentation demo</h2>
      <p>
        The original two-phone browser demo is still served by the previous app at the repository root (
        <code>npm run demo</code>). It will be retired once the new mobile app covers the same presentation.
      </p>
    </article>
  );
}
