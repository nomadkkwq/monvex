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

  /** One refresh at a time: concurrent 401s wait for the same rotation instead of racing (a reused refresh
   * token revokes the whole session server-side). */
  function refresh(): Promise<boolean> {
    if (!refreshing) {
      refreshing = (async () => {
        const refreshToken = config.tokens.getRefresh();
        if (!refreshToken) return false;
        const res = await send("/auth/refresh", { method: "POST", body: { refresh_token: refreshToken } }, null);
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
    const data: unknown = text ? JSON.parse(text) : undefined;
    if (!res.ok) {
      const body = (data as { error?: ApiErrorBody } | undefined)?.error;
      throw new ApiError(res.status, body ?? { code: `HTTP_${res.status}`, message: res.statusText, retryable: res.status >= 500 });
    }
    return data as T;
  }

  return { request, refresh, baseUrl };
}

export type ApiClient = ReturnType<typeof createApiClient>;
