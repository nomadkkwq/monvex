import Link from "next/link";

import { Logo } from "./logo";
import styles from "./site-chrome.module.css";

export function SiteHeader() {
  return (
    <header className={styles.header}>
      <div className={styles.inner}>
        <Link prefetch={false} href="/" className={styles.brand} aria-label="MONVEX home">
          <Logo />
          <span>MONVEX</span>
        </Link>
        <nav aria-label="Main" className={styles.nav}>
          <Link prefetch={false} href="/#features">Features</Link>
          <Link prefetch={false} href="/security/">Security</Link>
          <Link prefetch={false} href="/demo/">Demo</Link>
        </nav>
        <Link prefetch={false} href="/app/" className="btn btn-primary btn-sm">
          Open dashboard
        </Link>
      </div>
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className={styles.footer}>
      <div className={styles.inner}>
        <p className="muted">
          MONVEX runs on test networks and in a labelled demo mode. Mainnet, card payments, bank transfers and fiat
          on-ramps are not available.
        </p>
        <nav aria-label="Footer" className={styles.footerNav}>
          <Link prefetch={false} href="/security/">Security model</Link>
          <Link prefetch={false} href="/demo/">Demo mode</Link>
          <Link prefetch={false} href="/app/">Dashboard</Link>
        </nav>
      </div>
    </footer>
  );
}
