import type { ChainId } from '@/config';
import { chainPrivateKey, seedFromMnemonic } from '@/core/derive';
import { wipe } from '@/core/bytes';
import { secureDelete, secureGet, secureSet } from './secureStore';

export { secureDelete, secureGet, secureSet };

export const KEYS = {
  mnemonic: 'vault.mnemonic.v1',
  pinHash: 'pin.hash.v1',
  pinSalt: 'pin.salt.v1',
  pinAttempts: 'pin.attempts.v1',
  pinLockUntil: 'pin.lockUntil.v1',
  biometrics: 'bio.enabled.v1',
} as const;


export async function saveMnemonic(mnemonic: string) {
  await secureSet(KEYS.mnemonic, mnemonic);
}

export async function hasMnemonic(): Promise<boolean> {
  return (await secureGet(KEYS.mnemonic)) !== null;
}

export async function hasWallet(): Promise<boolean> {
  const [m, p] = await Promise.all([secureGet(KEYS.mnemonic), secureGet(KEYS.pinHash)]);
  return m !== null && p !== null;
}

export async function readMnemonicWords(): Promise<string[]> {
  let mnemonic = await secureGet(KEYS.mnemonic);
  if (!mnemonic) throw new Error('NO_WALLET');
  const words = mnemonic.split(' ');
  mnemonic = null;
  return words;
}

export async function withSeed<T>(fn: (seed: Uint8Array) => Promise<T> | T): Promise<T> {
  let mnemonic = await secureGet(KEYS.mnemonic);
  if (!mnemonic) throw new Error('NO_WALLET');
  let seed: Uint8Array | null = await seedFromMnemonic(mnemonic);
  mnemonic = null;
  try {
    return await fn(seed);
  } finally {
    wipe(seed);
    seed = null;
  }
}

export async function withPrivateKey<T>(chain: ChainId, fn: (key: Uint8Array) => Promise<T>): Promise<T> {
  return withSeed(async (seed) => {
    const key = chainPrivateKey(seed, chain);
    try {
      return await fn(key);
    } finally {
      wipe(key);
    }
  });
}

export async function wipeVault() {
  await Promise.all(Object.values(KEYS).map((k) => secureDelete(k).catch(() => {})));
}
