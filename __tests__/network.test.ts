import { useAppMode } from '@/env/mode';
import { loadSeries } from '@/services/chart';
import { fetchJson, firstOk } from '@/services/http';

const realFetch = global.fetch;
afterEach(() => {
  global.fetch = realFetch;
});

const respond = (status: number, body: unknown = {}) =>
  jest.fn(async () => ({ status, ok: status >= 200 && status < 300, json: async () => body }) as unknown as Response);

describe('network errors', () => {
  it('maps offline, rate limit and HTTP errors to typed errors', async () => {
    global.fetch = jest.fn(async () => {
      throw new TypeError('Failed to fetch');
    }) as unknown as typeof fetch;
    await expect(fetchJson('https://x.test')).rejects.toMatchObject({ code: 'NETWORK' });
    global.fetch = respond(429) as unknown as typeof fetch;
    await expect(fetchJson('https://x.test')).rejects.toMatchObject({ code: 'RATE_LIMIT' });
    global.fetch = respond(503) as unknown as typeof fetch;
    await expect(fetchJson('https://x.test')).rejects.toMatchObject({ code: 'HTTP_503' });
  });

  it('aborts a request that hangs past the timeout', async () => {
    global.fetch = jest.fn(
      (_url: string, init: RequestInit) =>
        new Promise((_, reject) => init.signal?.addEventListener('abort', () => reject(new Error('aborted')))),
    ) as unknown as typeof fetch;
    await expect(fetchJson('https://x.test', { timeoutMs: 20 })).rejects.toMatchObject({ code: 'NETWORK' });
  });

  it('falls back to the next RPC and reports the last error when all fail', async () => {
    const calls: string[] = [];
    const ok = await firstOk(['a', 'b'], async (u) => {
      calls.push(u);
      if (u === 'a') throw new Error('down');
      return u;
    });
    expect(ok).toBe('b');
    expect(calls).toEqual(['a', 'b']);
    await expect(firstOk(['a'], async () => Promise.reject(new Error('down')))).rejects.toThrow('down');
  });

  it('shows a chart error in TESTNET instead of simulated data', async () => {
    global.fetch = respond(500) as unknown as typeof fetch;
    useAppMode.setState({ mode: 'TESTNET' });
    await expect(loadSeries('ethereum', '1D', 3000)).rejects.toBeTruthy();
    useAppMode.setState({ mode: 'DEMO' });
    await expect(loadSeries('ethereum', '1D', 3000)).resolves.toMatchObject({ live: false });
  });
});
