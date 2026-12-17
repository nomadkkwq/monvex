const mockStore = new Map<string, string>();
jest.mock('expo-secure-store', () => ({
  WHEN_UNLOCKED_THIS_DEVICE_ONLY: 6,
  getItemAsync: jest.fn(async (k: string) => (mockStore.has(k) ? mockStore.get(k)! : null)),
  setItemAsync: jest.fn(async (k: string, v: string) => void mockStore.set(k, v)),
  deleteItemAsync: jest.fn(async (k: string) => void mockStore.delete(k)),
}));

import * as SecureStore from 'expo-secure-store';
import { getLockState, hashPin, isWeakPin, lockoutMs, setPin, verifyPin } from '@/security/pin';
import { KEYS, wipeVault } from '@/security/vault';
import { constantTimeEqual } from '@/core/random';
import { sanitizeLogArg } from '@/security/logger';

jest.setTimeout(60_000);

beforeEach(() => mockStore.clear());

describe('pin hashing', () => {
  test('stores scrypt hash and salt, never the pin', async () => {
    await setPin('482915');
    const values = [...mockStore.values()].join('|');
    expect(values).not.toContain('482915');
    expect(mockStore.get(KEYS.pinSalt)).toMatch(/^[0-9a-f]{32}$/);
    expect(mockStore.get(KEYS.pinHash)).toMatch(/^[0-9a-f]{64}$/);
    expect(SecureStore.setItemAsync).toHaveBeenCalledWith(KEYS.pinHash, expect.any(String), { keychainAccessible: 6 });
  });

  test('same pin with different salt gives different hash', async () => {
    const a = await hashPin('482915', new Uint8Array(16).fill(1));
    const b = await hashPin('482915', new Uint8Array(16).fill(2));
    expect(constantTimeEqual(a, b)).toBe(false);
    expect(a).toHaveLength(32);
  });

  test('verifies correct and rejects wrong pin', async () => {
    await setPin('482915');
    expect(await verifyPin('482915')).toEqual({ ok: true });
    expect(await verifyPin('482916')).toMatchObject({ ok: false, reason: 'wrong', attempts: 1, lockedUntil: null });
  });
});

describe('lockout', () => {
  test('policy', () => {
    expect(lockoutMs(4)).toBe(0);
    expect(lockoutMs(5)).toBe(60_000);
    expect(lockoutMs(9)).toBe(60_000);
    expect(lockoutMs(10)).toBe(15 * 60_000);
  });

  test('5 wrong attempts lock for a minute, correct pin is refused while locked', async () => {
    await setPin('482915');
    const t0 = 1_000_000;
    let last;
    for (let i = 0; i < 5; i++) last = await verifyPin('000000', t0);
    expect(last).toMatchObject({ ok: false, attempts: 5, lockedUntil: t0 + 60_000 });
    expect(await verifyPin('482915', t0 + 1000)).toEqual({ ok: false, reason: 'locked', lockedUntil: t0 + 60_000 });
    expect(await verifyPin('482915', t0 + 61_000)).toEqual({ ok: true });
    expect((await getLockState(t0 + 61_000)).attempts).toBe(0);
  });
});

describe('weak pins', () => {
  test.each(['000000', '111111', '123456', '654321', '234567', '987654', '121212'])('%s is weak', (p) => expect(isWeakPin(p)).toBe(true));
  test.each(['482915', '730164', '190283'])('%s is fine', (p) => expect(isWeakPin(p)).toBe(false));
  test('wrong format is rejected', () => expect(isWeakPin('12a456')).toBe(true));
});

describe('vault & logger', () => {
  test('wipe removes all keys', async () => {
    await setPin('482915');
    mockStore.set(KEYS.mnemonic, 'x');
    await wipeVault();
    expect(mockStore.size).toBe(0);
  });

  test('logger redacts phrases and keys', () => {
    expect(sanitizeLogArg('abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about')).toBe('[redacted]');
    expect(sanitizeLogArg('key ' + 'ab'.repeat(32))).toBe('[redacted]');
    expect(sanitizeLogArg({ mnemonic: 'x' })).toBe('[object]');
    expect(sanitizeLogArg('balance loaded')).toBe('balance loaded');
  });
});
