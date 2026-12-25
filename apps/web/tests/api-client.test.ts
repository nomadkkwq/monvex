import { describe, expect, it, vi } from "vitest";

import { ApiError, createApiClient, createIdempotencyKeys, type TokenStore } from "@/lib/api/client";
import { endpoints } from "@/lib/api/endpoints";
import type { TokenPair } from "@/lib/api/types";

function memoryStore(access: string | null, refresh: string | null): TokenStore & { saved: TokenPair[] } {
  const store = {
    access,
    refresh,
    saved: [] as TokenPair[],
    getAccess: () => store.access,
    getRefresh: () => store.refresh,
    save(t: TokenPair) {
      store.saved.push(t);
      store.access = t.access_token;
      store.refresh = t.refresh_token;
    },
    clear() {
      store.access = null;
      store.refresh = null;
    },
  };
  return store;
}

function json(status: number, body: unknown): Response {
  return new Response(body === undefined ? null : JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

const pair = (n: number): TokenPair => ({
  access_token: `access-${n}`,
  access_token_expires_at: "2030-01-01T00:00:00Z",
  refresh_token: `refresh-${n}`,
  refresh_token_expires_at: "2030-01-01T00:00:00Z",
  session_id: "s",
  user: { id: "u", email: "a@b.c", display_name: null, role: "user", locale: "en", fiat_currency: "USD", created_at: "" },
});

describe("api client", () => {
  it("sends mode, auth and idempotency headers", async () => {
    const fetchImpl = vi.fn(async () => json(201, { id: "x" }));
    const api = createApiClient({ baseUrl: "https://api.test/v1", tokens: memoryStore("tok", null), getMode: () => "DEMO", fetchImpl });
    await api.request("/payment-requests", { method: "POST", body: { a: 1 }, idempotencyKey: "key-12345678" });
    const [url, init] = fetchImpl.mock.calls[0] as unknown as [string, RequestInit];
    const headers = init.headers as Record<string, string>;
    expect(url).toBe("https://api.test/v1/payment-requests");
    expect(headers["X-App-Mode"]).toBe("DEMO");
    expect(headers.Authorization).toBe("Bearer tok");
    expect(headers["Idempotency-Key"]).toBe("key-12345678");
    expect(init.credentials).toBe("omit");
  });

  it("maps the error envelope to ApiError", async () => {
    const fetchImpl = vi.fn(async () =>
      json(503, { error: { code: "NOT_CONFIGURED", message: "No partner", retryable: false, request_id: "req-1" } }),
    );
    const api = createApiClient({ tokens: memoryStore(null, null), getMode: () => "TESTNET", fetchImpl });
    const err = await api.request("/exchange/quotes", { method: "POST", body: {} }).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(ApiError);
    expect(err).toMatchObject({ status: 503, code: "NOT_CONFIGURED", retryable: false, requestId: "req-1" });
  });

  it("turns network failures into a retryable error", async () => {
    const fetchImpl = vi.fn(async () => {
      throw new TypeError("Failed to fetch");
    });
    const api = createApiClient({ tokens: memoryStore(null, null), getMode: () => "TESTNET", fetchImpl });
    await expect(api.request("/assets")).rejects.toMatchObject({ code: "NETWORK_ERROR", retryable: true });
  });

  it("refreshes once for concurrent 401s and retries with the new token", async () => {
    const store = memoryStore("expired", "refresh-0");
    let refreshCalls = 0;
    const fetchImpl = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      if (String(input).endsWith("/auth/refresh")) {
        refreshCalls += 1;
        expect(JSON.parse(String(init?.body))).toEqual({ refresh_token: "refresh-0" });
        await new Promise((r) => setTimeout(r, 5));
        return json(200, pair(1));
      }
      const auth = (init?.headers as Record<string, string>).Authorization;
      return auth === "Bearer access-1" ? json(200, { ok: true }) : json(401, { error: { code: "TOKEN_EXPIRED", message: "", retryable: false } });
    });
    const api = createApiClient({ tokens: store, getMode: () => "TESTNET", fetchImpl });
    const results = await Promise.all([api.request("/me"), api.request("/wallets"), api.request("/notifications")]);
    expect(results).toEqual([{ ok: true }, { ok: true }, { ok: true }]);
    expect(refreshCalls).toBe(1);
    expect(store.saved).toHaveLength(1);
  });

  it("signs out when the refresh token is rejected", async () => {
    const store = memoryStore("expired", "refresh-0");
    const onSessionExpired = vi.fn();
    const fetchImpl = vi.fn(async () => json(401, { error: { code: "REFRESH_TOKEN_REUSED", message: "", retryable: false } }));
    const api = createApiClient({ tokens: store, getMode: () => "TESTNET", fetchImpl, onSessionExpired });
    await expect(api.request("/me")).rejects.toBeInstanceOf(ApiError);
    expect(onSessionExpired).toHaveBeenCalledOnce();
    expect(store.getRefresh()).toBeNull();
  });

  it("keeps the session when the API is busy or down", async () => {
    for (const status of [429, 500, 503]) {
      const store = memoryStore("expired", "refresh-0");
      const onSessionExpired = vi.fn();
      const fetchImpl = vi.fn(async (input: RequestInfo | URL) =>
        String(input).endsWith("/auth/refresh")
          ? new Response("<html>busy</html>", { status })
          : json(401, { error: { code: "TOKEN_EXPIRED", message: "", retryable: false } }),
      );
      const api = createApiClient({ tokens: store, getMode: () => "TESTNET", fetchImpl, onSessionExpired });
      await expect(api.request("/me")).rejects.toMatchObject({ status, code: `HTTP_${status}` });
      expect(onSessionExpired).not.toHaveBeenCalled();
      expect(store.getRefresh()).toBe("refresh-0");
    }
  });

  it("reports an HTML error page as a retryable API error", async () => {
    const fetchImpl = vi.fn(async () => new Response("<html>502 Bad Gateway</html>", { status: 502 }));
    const api = createApiClient({ tokens: memoryStore(null, null), getMode: () => "TESTNET", fetchImpl });
    const err = await api.request("/assets").catch((e: unknown) => e);
    expect(err).toBeInstanceOf(ApiError);
    expect(err).toMatchObject({ status: 502, retryable: true });
  });

  it("never sends the bearer token to public endpoints", async () => {
    const fetchImpl = vi.fn(async () => json(200, { public_id: "pr_x" }));
    const api = endpoints(createApiClient({ tokens: memoryStore("secret-token", null), getMode: () => "TESTNET", fetchImpl }));
    await api.publicPaymentRequest("pr_abc/../x");
    const [url, init] = fetchImpl.mock.calls[0] as unknown as [string, RequestInit];
    expect((init.headers as Record<string, string>).Authorization).toBeUndefined();
    expect(url).toContain("/public/payment-requests/pr_abc%2F..%2Fx");
  });
});

describe("idempotency keys", () => {
  it("repeats the key for the same body and changes it for an edited one", () => {
    const keys = createIdempotencyKeys();
    const first = keys.keyFor({ amount: "1" });
    expect(keys.keyFor({ amount: "1" })).toBe(first);
    const edited = keys.keyFor({ amount: "2" });
    expect(edited).not.toBe(first);
    keys.done();
    expect(keys.keyFor({ amount: "2" })).not.toBe(edited);
  });
});
