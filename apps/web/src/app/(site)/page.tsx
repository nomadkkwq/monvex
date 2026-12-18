import Link from "next/link";

import { SITE_DESCRIPTION, SITE_NAME, SITE_URL } from "@/lib/site";

import styles from "./landing.module.css";

const FEATURES = [
  {
    title: "Keys never leave your phone",
    body: "Your recovery phrase is generated and stored on the device, encrypted with your PIN in the platform's secure storage. Transactions are signed locally.",
  },
  {
    title: "Ethereum, TRON and Bitcoin",
    body: "One recovery phrase, standard derivation paths (BIP-44 / BIP-84). Addresses are checked per network so funds cannot go to the wrong chain.",
  },
  {
    title: "QR payments and payment links",
    body: "Request an exact amount with a QR code or a link. MONVEX marks it paid only after the transfer is confirmed on chain.",
  },
  {
    title: "Merchant payment requests",
    body: "Create requests from the dashboard or your server with an API key, and follow their verified status in real time.",
  },
  {
    title: "Honest transaction status",
    body: "Pending stays pending until the required confirmations are reached. Failed and dropped transactions are shown as such.",
  },
  {
    title: "Demo mode, clearly labelled",
    body: "Try every flow — swap, buy, sell — with simulated balances that are always marked as a demo and never mixed with real records.",
  },
];

const NETWORKS = [
  { name: "Ethereum", net: "Sepolia testnet", assets: "ETH" },
  { name: "TRON", net: "Nile testnet", assets: "TRX · USDT (TRC-20)" },
  { name: "Bitcoin", net: "testnet4", assets: "BTC (native SegWit)" },
];

const UNAVAILABLE = ["Mainnet funds", "Card payments", "Apple Pay / Google Pay", "Bank transfers", "Real exchange liquidity"];

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  name: SITE_NAME,
  applicationCategory: "FinanceApplication",
  operatingSystem: "iOS, Android, Web",
  description: SITE_DESCRIPTION,
  url: SITE_URL,
};

export default function LandingPage() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />

      <section className={styles.hero}>
        <div className={styles.heroCopy}>
          <p className={styles.eyebrow}>Non-custodial · Multi-chain · Open about its limits</p>
          <h1 className={styles.title}>
            Your keys. Your crypto.
            <br />
            <span className={styles.titleAccent}>Every chain in one wallet.</span>
          </h1>
          <p className={styles.lead}>
            MONVEX keeps your recovery phrase on your phone and signs every transaction there. The server only sees
            public addresses and verifies what happened on chain.
          </p>
          <div className={styles.ctas}>
            <Link prefetch={false} href="/app/" className="btn btn-primary">
              Open web dashboard
            </Link>
            <Link prefetch={false} href="/security/" className="btn btn-secondary">
              How we protect you
            </Link>
          </div>
          <p className={styles.status}>
            <span className="badge badge-warning">Testnet</span>
            <span className="muted">Real test networks today. Mainnet stays off until an external security audit.</span>
          </p>
        </div>

        <div className={styles.device} aria-label="Illustration of the MONVEX app with demo data" role="img">
          <div className={styles.deviceScreen}>
            <div className={styles.deviceTop}>
              <span className={styles.deviceLabel}>Total balance</span>
              <span className="badge badge-demo">Demo data</span>
            </div>
            <p className={`${styles.deviceBalance} tabular`}>$12,480.50</p>
            <div className={styles.deviceActions}>
              <span>Send</span>
              <span>Receive</span>
              <span>Swap</span>
            </div>
            <ul className={styles.deviceAssets}>
              <li>
                <span className={styles.coin} data-coin="usdt">
                  U
                </span>
                <span>Tether USD</span>
                <span className="tabular">4,200.00</span>
              </li>
              <li>
                <span className={styles.coin} data-coin="eth">
                  E
                </span>
                <span>Ethereum</span>
                <span className="tabular">1.8250</span>
              </li>
              <li>
                <span className={styles.coin} data-coin="btc">
                  B
                </span>
                <span>Bitcoin</span>
                <span className="tabular">0.0420</span>
              </li>
              <li>
                <span className={styles.coin} data-coin="trx">
                  T
                </span>
                <span>TRON</span>
                <span className="tabular">2,150.00</span>
              </li>
            </ul>
          </div>
        </div>
      </section>

      <section id="features" className={styles.section} aria-labelledby="features-title">
        <h2 id="features-title" className={styles.sectionTitle}>
          Built like a bank app. Owned like cash.
        </h2>
        <ul className={styles.features}>
          {FEATURES.map((f) => (
            <li key={f.title} className={styles.feature}>
              <h3>{f.title}</h3>
              <p className="muted">{f.body}</p>
            </li>
          ))}
        </ul>
      </section>

      <section className={styles.section} aria-labelledby="networks-title">
        <h2 id="networks-title" className={styles.sectionTitle}>
          Supported networks
        </h2>
        <div className={styles.split}>
          <ul className={`list ${styles.networks}`}>
            {NETWORKS.map((n) => (
              <li key={n.name} className="row">
                <div>
                  <strong>{n.name}</strong>
                  <p className="muted">{n.assets}</p>
                </div>
                <span className="badge badge-warning">{n.net}</span>
              </li>
            ))}
          </ul>
          <div className={styles.notYet}>
            <h3>Not available yet</h3>
            <p className="muted">
              These need licensed partners, audits and legal review. MONVEX shows them as unavailable instead of
              pretending they work.
            </p>
            <ul>
              {UNAVAILABLE.map((u) => (
                <li key={u}>{u}</li>
              ))}
            </ul>
          </div>
        </div>
      </section>

      <section className={`${styles.section} ${styles.cta}`}>
        <h2 className={styles.sectionTitle}>Request a payment in seconds</h2>
        <p className="muted">
          Sign in to the dashboard, add a receiving address and share a payment link. The payer sees the exact amount,
          network and a QR code.
        </p>
        <Link prefetch={false} href="/app/payment-requests/" className="btn btn-primary">
          Create a payment request
        </Link>
      </section>
    </>
  );
}
