import { describe, expect, it } from "vitest";

import { formatCrypto, fromBaseUnits, shortAddress, statusTone, timeUntil, validateAmount } from "@/lib/format";
import { payUrl } from "@/lib/links";

describe("fromBaseUnits", () => {
  it("converts exactly without floats", () => {
    expect(fromBaseUnits("25500000", 6)).toBe("25.5");
    expect(fromBaseUnits("1000000000000000000", 18)).toBe("1");
    expect(fromBaseUnits("1", 18)).toBe("0.000000000000000001");
    expect(fromBaseUnits("0", 8)).toBe("0");
    expect(fromBaseUnits("123", 0)).toBe("123");
    expect(fromBaseUnits("-150", 2)).toBe("-1.5");
    // 2^256 - 1 survives intact
    expect(fromBaseUnits("115792089237316195423570985008687907853269984665640564039457584007913129639935", 18)).toBe(
      "115792089237316195423570985008687907853269984665640564039457.584007913129639935",
    );
  });

  it("rejects non-integers", () => {
    expect(() => fromBaseUnits("1.5", 6)).toThrow();
    expect(() => fromBaseUnits("1e6", 6)).toThrow();
  });
});

describe("validateAmount", () => {
  it("enforces format and asset precision", () => {
    expect(validateAmount("", 6)).toBe("empty");
    expect(validateAmount("1,5", 6)).toBe("format");
    expect(validateAmount("-1", 6)).toBe("format");
    expect(validateAmount("1.1234567", 6)).toBe("precision");
    expect(validateAmount("0.000", 6)).toBe("zero");
    expect(validateAmount("0.000001", 6)).toBeNull();
    expect(validateAmount("25.5", 6)).toBeNull();
  });
});

describe("display helpers", () => {
  it("formats crypto amounts with grouping", () => {
    expect(formatCrypto("12345.678900", "USDT")).toBe("12,345.6789 USDT");
    expect(formatCrypto("0.123456789123", "ETH", 6)).toBe("0.123456 ETH");
    expect(formatCrypto("0", "ETH")).toBe("0 ETH");
    expect(formatCrypto("0.000000000000000123", "ETH")).toBe("<0.00000001 ETH");
  });

  it("shortens addresses", () => {
    expect(shortAddress("0x9858EfFD232B4033E47d90003D41EC34EcaEda94")).toBe("0x9858…da94");
    expect(shortAddress("short")).toBe("short");
  });

  it("maps statuses to honest tones", () => {
    expect(statusTone("confirmed")).toBe("success");
    expect(statusTone("pending")).toBe("warning");
    expect(statusTone("dropped")).toBe("danger");
    expect(statusTone("simulated_paid")).toBe("demo");
  });

  it("describes remaining time", () => {
    const now = Date.parse("2026-01-01T00:00:00Z");
    expect(timeUntil("2025-12-31T23:59:00Z", now)).toBe("expired");
    expect(timeUntil("2026-01-01T00:30:00Z", now)).toBe("30 min");
    expect(timeUntil("2026-01-01T02:05:00Z", now)).toBe("2 h 5 min");
  });

  it("builds public payment page links", () => {
    expect(payUrl("pr_abc-123_XYZ", "https://monvex.example")).toBe("https://monvex.example/pay/?id=pr_abc-123_XYZ");
  });
});
