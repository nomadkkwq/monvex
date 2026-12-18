import type { Metadata } from "next";
import { Suspense } from "react";

import { Logo } from "@/components/logo";

import { PaymentView } from "./payment-view";
import styles from "./pay.module.css";

export const metadata: Metadata = {
  title: "Payment request",
  description: "Pay a MONVEX payment request: exact amount, network and a QR code for your wallet.",
  robots: { index: false, follow: false },
};

export default function PayPage() {
  return (
    <main id="main" className={styles.page}>
      <div className={styles.brand}>
        <Logo size={24} />
        <span>MONVEX</span>
      </div>
      <Suspense fallback={<div className={`card ${styles.card}`} aria-busy="true" />}>
        <PaymentView />
      </Suspense>
      <p className={styles.footnote}>
        MONVEX never asks for your recovery phrase. Pay from your own wallet and double-check the network.
      </p>
    </main>
  );
}
