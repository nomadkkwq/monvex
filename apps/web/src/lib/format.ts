// Display helpers. Amounts arrive from the API as decimal strings; they are never parsed into floats for money math.

const FIAT_SYMBOL: Record<string, string> = { USD: "$", EUR: "€", AED: "AED ", CNY: "¥", KZT: "₸" };

/** Base-unit integer string -> decimal string, exact (BigInt), trailing zeros trimmed. */
export function fromBaseUnits(value: string, decimals: number): string {
  if (!/^-?\d+$/.test(value)) throw new Error(`not an integer: ${value}`);
  const negative = value.startsWith("-");
  const digits = (negative ? value.slice(1) : value).replace(/^0+(?=\d)/, "");
  const padded = digits.padStart(decimals + 1, "0");
  const whole = padded.slice(0, padded.length - decimals) || "0";
  const frac = decimals > 0 ? padded.slice(-decimals).replace(/0+$/, "") : "";
  return `${negative ? "-" : ""}${whole}${frac ? `.${frac}` : ""}`;
}

/** Exact sum of base-unit integer strings as a decimal string. */
export function sumBaseUnits(values: string[], decimals: number): string {
  return fromBaseUnits(values.reduce((sum, v) => sum + BigInt(v), 0n).toString(), decimals);
}

/** Validates a user-typed decimal amount against an asset's precision. Returns an error key or null. */
export function validateAmount(input: string, decimals: number): "empty" | "format" | "precision" | "zero" | null {
  const value = input.trim();
  if (!value) return "empty";
  if (!/^\d+(\.\d+)?$/.test(value)) return "format";
  const frac = value.split(".")[1] ?? "";
  if (frac.length > decimals) return "precision";
  if (/^0+(\.0+)?$/.test(value)) return "zero";
  return null;
}

/** Groups the integer part with thin separators and caps the fraction for display only. */
export function formatCrypto(decimal: string, symbol: string, maxFraction = 8): string {
  const [whole = "0", frac = ""] = decimal.split(".");
  const grouped = whole.replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  const shown = frac.slice(0, maxFraction).replace(/0+$/, "");
  // An amount below the shown precision is small, not zero.
  if (!shown && /^0*$/.test(whole) && /[1-9]/.test(frac)) return `<0.${"0".repeat(maxFraction - 1)}1 ${symbol}`;
  return `${grouped}${shown ? `.${shown}` : ""} ${symbol}`;
}

export function formatFiat(amount: number, currency: string): string {
  if (!Number.isFinite(amount)) return "—";
  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency,
      maximumFractionDigits: amount !== 0 && Math.abs(amount) < 1 ? 4 : 2,
    }).format(amount);
  } catch {
    return `${FIAT_SYMBOL[currency] ?? ""}${amount.toFixed(2)}`;
  }
}

export function shortAddress(address: string, head = 6, tail = 4): string {
  return address.length <= head + tail + 1 ? address : `${address.slice(0, head)}…${address.slice(-tail)}`;
}

export function formatDateTime(iso: string): string {
  return new Intl.DateTimeFormat("en-GB", { dateStyle: "medium", timeStyle: "short" }).format(new Date(iso));
}

export function timeUntil(iso: string, now: number = Date.now()): string {
  const ms = new Date(iso).getTime() - now;
  if (ms <= 0) return "expired";
  const minutes = Math.floor(ms / 60_000);
  if (minutes < 1) return "less than a minute";
  if (minutes < 60) return `${minutes} min`;
  const hours = Math.floor(minutes / 60);
  if (hours < 48) return `${hours} h ${minutes % 60} min`;
  return `${Math.floor(hours / 24)} days`;
}

export const STATUS_LABEL: Record<string, string> = {
  pending: "Pending",
  confirmed: "Confirmed",
  failed: "Failed",
  dropped: "Not found on chain",
  simulated: "Simulated (demo)",
  open: "Awaiting payment",
  pending_verification: "Verifying payment",
  paid: "Paid",
  expired: "Expired",
  cancelled: "Cancelled",
  simulated_paid: "Paid (demo simulation)",
};

export type Tone = "neutral" | "success" | "warning" | "danger" | "demo";

export function statusTone(status: string): Tone {
  if (status === "confirmed" || status === "paid") return "success";
  if (status === "failed" || status === "dropped" || status === "cancelled" || status === "expired") return "danger";
  if (status === "simulated" || status === "simulated_paid") return "demo";
  if (status === "pending" || status === "pending_verification" || status === "open") return "warning";
  return "neutral";
}
