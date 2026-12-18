"use client";

import { useEffect, useState } from "react";

/** Renders a QR code as inline SVG. The encoder is loaded on demand so it never weighs on other pages. */
export function QrCode({ value, size = 220, label }: { value: string; size?: number; label: string }) {
  const [svg, setSvg] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let cancelled = false;
    import("qrcode")
      .then((qr) => qr.toString(value, { type: "svg", errorCorrectionLevel: "M", margin: 1, color: { dark: "#070809", light: "#ffffff" } }))
      .then((markup) => {
        if (!cancelled) setSvg(markup);
      })
      .catch(() => {
        if (!cancelled) setFailed(true);
      });
    return () => {
      cancelled = true;
    };
  }, [value]);

  return (
    <div
      role="img"
      aria-label={label}
      style={{ width: size, height: size, borderRadius: 16, background: "#fff", padding: 10, flex: "none" }}
    >
      {svg ? (
        // The markup comes from the local qrcode encoder, not from user or server HTML.
        <div style={{ width: "100%", height: "100%" }} dangerouslySetInnerHTML={{ __html: svg }} />
      ) : failed ? (
        <p style={{ color: "#070809", fontSize: 13 }}>QR code unavailable — use the address below.</p>
      ) : (
        <span className="skeleton" style={{ width: "100%", height: "100%", opacity: 0.15 }} aria-hidden="true" />
      )}
    </div>
  );
}
