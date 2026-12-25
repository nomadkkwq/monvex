import type { ApiErrorBody, AppMode, TokenPair } from "./types";

export const API_URL = (process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8000/v1").replace(/\/+$/, "");

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly retryable: boolean;
  readonly requestId?: string;
  readonly details?: Record<string, unknown> | null;

  constructor(status: number, body: ApiErrorBody) {
    super(body.message);
    this.name = "ApiError";
    this.status = status;
    this.code = body.code;
    this.retryable = body.retryable;
    this.requestId = body.request_id;
    this.details = body.details;
  }
}

/** Where the client keeps tokens. Kept behind an interface so tests and the session module can swap it. */
export interface TokenStore {
  getAccess(): string | null;
  getRefresh(): string | null;
  save(tokens: TokenPair): void;
  clear(): void;
}

export interface RequestOptions {
  method?: "GET" | "POST" | "PUT" | "PATCH" | "DELETE";
  body?: unknown;
  query?: Record<string, string | number | undefined | null>;
  /** Send the bearer token (default true). Public endpoints pass false. */
  auth?: boolean;
  /** Required by the API for money-related POSTs. */
  idempotencyKey?: string;
  signal?: AbortSignal;
}

export interface ApiClientConfig {
  baseUrl?: string;
  tokens: TokenStore;
  getMode: () => AppMode;
  onSessionExpired?: () => void;
  fetchImpl?: typeof fetch;
}

const NETWORK_ERROR: ApiErrorBody = {
  code: "NETWORK_ERROR",
  message: "Cannot reach the MONVEX API. Check your connection and try again.",
  retryable: true,
};

/** The error envelope of a failed answer. A proxy in front of the API may send HTML or nothing at all. */
function failure(res: Response, text: string): ApiError {
  let body: ApiErrorBody | undefined;
  try {
    body = (JSON.parse(text) as { error?: ApiErrorBody } | null)?.error;
  } catch {
    body = undefined;
  }
  return new ApiError(
    res.status,
    body ?? { code: `HTTP_${res.status}`, message: "The MONVEX API did not answer correctly. Try again shortly.", retryable: res.status >= 500 },
  );
}

/**
 * One idempotency key per distinct request body. Repeating the same body (double click, retry after a timeout) reuses
 * the key, so it cannot be executed twice; an edited body gets a new key, because the API refuses to reuse one.
 */
export function createIdempotencyKeys(newKey: () => string = newIdempotencyKey) {
  let last: { body: string; key: string } | null = null;
  return {
    keyFor(body: unknown): string {
      const text = JSON.stringify(body);
      if (last?.body !== text) last = { body: text, key: newKey() };
      return last.key;
    },
    /** After success: the same body again is a new, intended request. */
    done(): void {
      last = null;
    },
  };
}

export function newIdempotencyKey(): string {
  return crypto.randomUUID();
}

export function createApiClient(config: ApiClientConfig) {
  const baseUrl = (config.baseUrl ?? API_URL).replace(/\/+$/, "");
  const doFetch = config.fetchImpl ?? ((...args: Parameters<typeof fetch>) => fetch(...args));
  let refreshing: Promise<boolean> | null = null;

  async function send(path: string, opts: RequestOptions, token: string | null): Promise<Response> {
    const url = new URL(baseUrl + path);
    for (const [k, v] of Object.entries(opts.query ?? {})) {
      if (v !== undefined && v !== null && v !== "") url.searchParams.set(k, String(v));
    }
    const headers: Record<string, string> = { Accept: "application/json", "X-App-Mode": config.getMode() };
    if (opts.body !== undefined) headers["Content-Type"] = "application/json";
    if (token) headers.Authorization = `Bearer ${token}`;
    if (opts.idempotencyKey) headers["Idempotency-Key"] = opts.idempotencyKey;
    try {
      return await doFetch(url.toString(), {
        method: opts.method ?? "GET",
        headers,
        body: opts.body === undefined ? undefined : JSON.stringify(opts.body),
        signal: opts.signal,
        credentials: "omit",
        cache: "no-store",
      });
    } catch (err) {
      if (err instanceof DOMException && err.name === "AbortError") throw err;
      throw new ApiError(0, NETWORK_ERROR);
    }
  }

  /** False when the session is over. Throws when the API could not answer; the session is then kept.
   * One refresh at a time: concurrent 401s wait for the same rotation instead of racing (a reused refresh
   * token revokes the whole session server-side). */
  function refresh(): Promise<boolean> {
    if (!refreshing) {
      refreshing = (async () => {
        const refreshToken = config.tokens.getRefresh();
        if (!refreshToken) return false;
        const res = await send("/auth/refresh", { method: "POST", body: { refresh_token: refreshToken } }, null);
        // Only a refusal ends the session. A rate limit or an outage must not sign anybody out.
        if (res.status === 429 || res.status >= 500) throw failure(res, await res.text());
        if (!res.ok) {
          config.tokens.clear();
          config.onSessionExpired?.();
          return false;
        }
        config.tokens.save((await res.json()) as TokenPair);
        return true;
      })().finally(() => {
        refreshing = null;
      });
    }
    return refreshing;
  }

  async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
    const useAuth = opts.auth !== false;
    let res = await send(path, opts, useAuth ? config.tokens.getAccess() : null);
    if (res.status === 401 && useAuth && config.tokens.getRefresh()) {
      if (await refresh()) res = await send(path, opts, config.tokens.getAccess());
    }
    if (res.status === 204) return undefined as T;
    const text = await res.text();
    if (!res.ok) throw failure(res, text);
    return (text ? JSON.parse(text) : undefined) as T;
  }

  return { request, refresh, baseUrl };
}

export type ApiClient = ReturnType<typeof createApiClient>;
