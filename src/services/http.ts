import { HTTP_TIMEOUT_MS } from '@/config';
import { ChainError } from '@/core/types';

export async function fetchJson<T>(url: string, init: RequestInit & { timeoutMs?: number } = {}): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), init.timeoutMs ?? HTTP_TIMEOUT_MS);
  try {
    const res = await fetch(url, { ...init, signal: controller.signal, headers: { Accept: 'application/json', ...(init.headers ?? {}) } });
    if (res.status === 429) throw new ChainError('RATE_LIMIT');
    if (!res.ok) throw new ChainError('HTTP_' + res.status);
    return (await res.json()) as T;
  } catch (e) {
    if (e instanceof ChainError) throw e;
    throw new ChainError('NETWORK');
  } finally {
    clearTimeout(timer);
  }
}

export async function firstOk<T>(urls: string[], fn: (url: string) => Promise<T>): Promise<T> {
  let lastError: unknown = new ChainError('NETWORK');
  for (const url of urls) {
    try {
      return await fn(url);
    } catch (e) {
      lastError = e;
    }
  }
  throw lastError;
}
