export function hasSecureRandom(): boolean {
  const c = (globalThis as { crypto?: { getRandomValues?: unknown } }).crypto;
  return typeof c?.getRandomValues === 'function';
}

export function assertSecureRandom() {
  if (!hasSecureRandom()) throw new Error('SECURE_RANDOM_UNAVAILABLE');
}

export function randomInt(maxExclusive: number): number {
  assertSecureRandom();
  if (maxExclusive <= 0 || maxExclusive > 2 ** 32) throw new RangeError('randomInt range');
  const limit = Math.floor(2 ** 32 / maxExclusive) * maxExclusive;
  const buf = new Uint32Array(1);
  for (;;) {
    crypto.getRandomValues(buf);
    if (buf[0] < limit) return buf[0] % maxExclusive;
  }
}

export function shuffle<T>(items: T[]): T[] {
  const a = [...items];
  for (let i = a.length - 1; i > 0; i--) {
    const j = randomInt(i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

export function constantTimeEqual(a: Uint8Array, b: Uint8Array): boolean {
  let diff = a.length ^ b.length;
  const n = Math.max(a.length, b.length);
  for (let i = 0; i < n; i++) diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  return diff === 0;
}
