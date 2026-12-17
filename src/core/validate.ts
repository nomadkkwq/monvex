import { bech32, bech32m } from '@scure/base';
import type { ChainId } from '@/config';
import { base58check, toChecksumAddress } from './derive';

export type AddressError = 'empty' | 'format' | 'checksum' | 'network';
export type AddressCheck = { ok: true; address: string } | { ok: false; error: AddressError };

export function checkEthAddress(input: string): AddressCheck {
  const a = input.trim();
  if (!a) return { ok: false, error: 'empty' };
  if (!/^0x[0-9a-fA-F]{40}$/.test(a)) return { ok: false, error: 'format' };
  const body = a.slice(2);
  const mixed = body !== body.toLowerCase() && body !== body.toUpperCase();
  const checksummed = toChecksumAddress(a);
  if (mixed && checksummed !== a) return { ok: false, error: 'checksum' };
  return { ok: true, address: checksummed };
}

export function checkTronAddress(input: string): AddressCheck {
  const a = input.trim();
  if (!a) return { ok: false, error: 'empty' };
  if (!/^T[1-9A-HJ-NP-Za-km-z]{33}$/.test(a)) {
    if (/^0x[0-9a-fA-F]{40}$/.test(a)) return { ok: false, error: 'network' };
    return { ok: false, error: 'format' };
  }
  let bytes: Uint8Array;
  try {
    bytes = base58check.decode(a);
  } catch {
    return { ok: false, error: 'checksum' };
  }
  if (bytes.length !== 21 || bytes[0] !== 0x41) return { ok: false, error: 'format' };
  return { ok: true, address: a };
}

export function checkBtcTestnetAddress(input: string): AddressCheck {
  const a = input.trim();
  if (!a) return { ok: false, error: 'empty' };
  const lower = a.toLowerCase();
  if (lower.startsWith('bc1')) return { ok: false, error: 'network' };
  if (!lower.startsWith('tb1')) return { ok: false, error: 'format' };
  if (a !== lower && a !== a.toUpperCase()) return { ok: false, error: 'format' };
  try {
    const decoded = lower.startsWith('tb1q') ? bech32.decode(lower as `${string}1${string}`) : bech32m.decode(lower as `${string}1${string}`);
    if (decoded.prefix !== 'tb') return { ok: false, error: 'network' };
  } catch {
    return { ok: false, error: 'checksum' };
  }
  return { ok: true, address: lower };
}

export function checkAddress(chain: ChainId, input: string): AddressCheck {
  if (chain === 'eth') return checkEthAddress(input);
  if (chain === 'tron') return checkTronAddress(input);
  return checkBtcTestnetAddress(input);
}

export function sameAddress(chain: ChainId, a: string, b: string): boolean {
  return chain === 'tron' ? a.trim() === b.trim() : a.trim().toLowerCase() === b.trim().toLowerCase();
}

function significant(chain: ChainId, a: string): string {
  const t = a.trim();
  if (chain === 'eth') return t.slice(2).toLowerCase();
  if (chain === 'tron') return t.slice(1);
  return t.toLowerCase().replace(/^tb1/, '');
}

export function isLookalike(chain: ChainId, candidate: string, known: string): boolean {
  if (sameAddress(chain, candidate, known)) return false;
  const a = significant(chain, candidate);
  const b = significant(chain, known);
  if (a.length < 8 || b.length < 8) return false;
  return a.slice(0, 4) === b.slice(0, 4) && a.slice(-4) === b.slice(-4);
}

export function findLookalike(chain: ChainId, candidate: string, knownRecipients: string[]): string | null {
  return knownRecipients.find((k) => isLookalike(chain, candidate, k)) ?? null;
}
