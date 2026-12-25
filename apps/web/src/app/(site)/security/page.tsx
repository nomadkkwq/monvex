import type { Metadata } from "next";

import styles from "../prose.module.css";

export const metadata: Metadata = {
  title: "Security model",
  description:
    "How MONVEX protects your crypto: keys generated and kept on your device, local signing, verified transaction " +
    "status, and an honest list of current limitations.",
  alternates: { canonical: "/security/" },
};

export default function SecurityPage() {
  return (
    <article className={styles.prose}>
      <p className={styles.eyebrow}>Security</p>
      <h1>What MONVEX can and cannot see</h1>
      <p className={styles.lead}>
        MONVEX is non-custodial. We designed the system so that a compromise of our servers cannot move your funds.
      </p>

      <h2>On your phone</h2>
      <ul>
        <li>
          The 24-word recovery phrase (BIP-39, 256 bits of entropy) is generated on the device from the operating
          system&apos;s secure random number generator. 12-word phrases from other wallets can be imported.
        </li>
        <li>
          It is encrypted with a key derived from your PIN (scrypt) and stored in the platform keystore — Keychain on
          iOS, Keystore-backed encrypted storage on Android.
        </li>
        <li>Every transaction is built, shown to you for review, and signed on the device.</li>
        <li>Addresses are validated per network (checksums, prefixes) before you can send.</li>
        <li>Repeated wrong PINs lock the wallet for increasing periods.</li>
      </ul>

      <h2>On our servers</h2>
      <ul>
        <li>
          Only public data: your account e-mail, the public addresses you choose to register, and transaction hashes.
        </li>
        <li>
          The API rejects any request that contains a recovery phrase, private key or PIN field, before it reaches
          application code.
        </li>
        <li>
          A transaction you report starts as <em>pending</em>. It becomes <em>confirmed</em> only after our servers
          find it on chain with the required confirmations — never because a client said so.
        </li>
        <li>Passwords are hashed with Argon2id. Sessions use short-lived tokens with rotation and reuse detection.</li>
      </ul>

      <h2>In the web dashboard</h2>
      <ul>
        <li>The website never asks for, generates or stores a recovery phrase or private key.</li>
        <li>
          It shows balances of public addresses (watch-only), payment requests and verified transaction records.
        </li>
        <li>No third-party scripts, trackers or ads are loaded.</li>
      </ul>

      <h2>Current limitations</h2>
      <ul>
        <li>MONVEX currently runs on test networks only. Testnet coins have no monetary value.</li>
        <li>No external security audit has been completed yet; mainnet stays disabled until one is.</li>
        <li>
          We do not claim hardware-backed key protection beyond what the operating system&apos;s keystore provides.
        </li>
        <li>
          If you lose your phone and your recovery phrase, nobody — including MONVEX — can restore your wallet.
        </li>
      </ul>
    </article>
  );
}
