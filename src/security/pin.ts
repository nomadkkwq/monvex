import { scryptAsync } from '@noble/hashes/scrypt.js';
import { randomBytes } from '@noble/hashes/utils.js';
import { SECURITY } from '@/config';
import { bytesToHex, hexToBytes, utf8ToBytes } from '@/core/bytes';
import { constantTimeEqual } from '@/core/random';
import { KEYS, secureDelete, secureGet, secureSet } from './vault';

export type PinResult = { ok: true } | { ok: false; reason: 'wrong'; attempts: number; lockedUntil: number | null } | { ok: false; reason: 'locked'; lockedUntil: number };

export const isPinFormat = (pin: string) => new RegExp(`^\\d{${SECURITY.pinLength}}$`).test(pin);

export function isWeakPin(pin: string): boolean {
  if (!isPinFormat(pin)) return true;
  if (/^(\d)\1+$/.test(pin)) return true;
  const digits = pin.split('').map(Number);
  const steps = digits.slice(1).map((d, i) => d - digits[i]);
  if (steps.every((s) => s === 1) || steps.every((s) => s === -1)) return true;
  if (['123123', '121212', '112233', '102030', '123321', '111222', '000111', '696969', '520520'].includes(pin)) return true;
  return false;
}

export function lockoutMs(attempts: number): number {
  for (const rule of SECURITY.lockouts) if (attempts >= rule.after) return rule.ms;
  return 0;
}

export async function hashPin(pin: string, salt: Uint8Array): Promise<Uint8Array> {
  return scryptAsync(utf8ToBytes(pin), salt, SECURITY.scrypt);
}

export async function setPin(pin: string) {
  if (!isPinFormat(pin)) throw new Error('PIN_FORMAT');
  const salt = randomBytes(16);
  const hash = await hashPin(pin, salt);
  await secureSet(KEYS.pinSalt, bytesToHex(salt));
  await secureSet(KEYS.pinHash, bytesToHex(hash));
  await resetAttempts();
}

export async function hasPin(): Promise<boolean> {
  return (await secureGet(KEYS.pinHash)) !== null;
}

export async function getLockState(now = Date.now()): Promise<{ attempts: number; lockedUntil: number | null }> {
  const [a, l] = await Promise.all([secureGet(KEYS.pinAttempts), secureGet(KEYS.pinLockUntil)]);
  const attempts = Number(a ?? 0) || 0;
  const until = Number(l ?? 0) || 0;
  return { attempts, lockedUntil: until > now ? until : null };
}

async function resetAttempts() {
  await secureSet(KEYS.pinAttempts, '0');
  await secureDelete(KEYS.pinLockUntil);
}

export async function verifyPin(pin: string, now = Date.now()): Promise<PinResult> {
  const state = await getLockState(now);
  if (state.lockedUntil) return { ok: false, reason: 'locked', lockedUntil: state.lockedUntil };
  const [hashHex, saltHex] = await Promise.all([secureGet(KEYS.pinHash), secureGet(KEYS.pinSalt)]);
  if (!hashHex || !saltHex) throw new Error('NO_PIN');
  const candidate = await hashPin(isPinFormat(pin) ? pin : '', hexToBytes(saltHex));
  if (isPinFormat(pin) && constantTimeEqual(candidate, hexToBytes(hashHex))) {
    await resetAttempts();
    return { ok: true };
  }
  const attempts = state.attempts + 1;
  await secureSet(KEYS.pinAttempts, String(attempts));
  const ms = lockoutMs(attempts);
  const lockedUntil = ms ? now + ms : null;
  if (lockedUntil) await secureSet(KEYS.pinLockUntil, String(lockedUntil));
  return { ok: false, reason: 'wrong', attempts, lockedUntil };
}
