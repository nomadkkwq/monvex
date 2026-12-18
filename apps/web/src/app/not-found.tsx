import Link from "next/link";

export default function NotFound() {
  return (
    <main id="main" style={{ minHeight: "100dvh", display: "grid", placeItems: "center", padding: 24, textAlign: "center" }}>
      <div style={{ display: "grid", gap: 16, justifyItems: "center" }}>
        <p className="muted">404</p>
        <h1 style={{ fontSize: 28 }}>This page does not exist</h1>
        <Link prefetch={false} href="/" className="btn btn-primary">
          Back to MONVEX
        </Link>
      </div>
    </main>
  );
}
