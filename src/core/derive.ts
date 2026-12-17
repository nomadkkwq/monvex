import { mnemonicToSeed } from '@scure/bip39';
import { HDKey } from '@scure/bip32';
import { secp256k1 } from '@noble/curves/secp256k1.js';
import { keccak_256 } from '@noble/hashes/sha3.js';
import { sha256 } from '@noble/hashes/sha2.js';
import { createBase58check } from '@scure/base';
import { NETWORK, TEST_NETWORK, p2wpkh } from '@scure/btc-signer';
import { PATHS, type ChainId } from '@/config';
import { bytesToHex, concatBytes, wipe } from './bytes';

export type Addresses = { eth: string; tron: string; btc: string };

export const base58check = createBase58check(sha256);

export async function seedFromMnemonic(mnemonic: string): Promise<Uint8Array> {
  return mnemonicToSeed(mnemonic);
}

export function privateKeyAt(seed: Uint8Array, path: string): Uint8Array {
  const node = HDKey.fromMasterSeed(seed).derive(path);
  if (!node.privateKey) throw new Error('DERIVE_FAILED');
  const key = Uint8Array.from(node.privateKey);
  node.wipePrivateData();
  return key;
}

export function evmAddressBytes(privateKey: Uint8Array): Uint8Array {
  const pub = secp256k1.getPublicKey(privateKey, false);
  return keccak_256(pub.subarray(1)).subarray(12);
}

export function toChecksumAddress(addr: string): string {
  const lower = addr.toLowerCase().replace(/^0x/, '');
  const hash = bytesToHex(keccak_256(new TextEncoder().encode(lower)));
  let out = '0x';
  for (let i = 0; i < lower.length; i++) out += parseInt(hash[i], 16) >= 8 ? lower[i].toUpperCase() : lower[i];
  return out;
}

export const ethAddressFromKey = (privateKey: Uint8Array) => toChecksumAddress(bytesToHex(evmAddressBytes(privateKey)));

export const tronAddressFromKey = (privateKey: Uint8Array) =>
  base58check.encode(concatBytes(Uint8Array.of(0x41), evmAddressBytes(privateKey)));

export function btcAddressFromKey(privateKey: Uint8Array, mainnet = false): string {
  const pub = secp256k1.getPublicKey(privateKey, true);
  const address = p2wpkh(pub, mainnet ? NETWORK : TEST_NETWORK).address;
  if (!address) throw new Error('DERIVE_FAILED');
  return address;
}

export function deriveAddresses(seed: Uint8Array): Addresses {
  const ethKey = privateKeyAt(seed, PATHS.eth);
  const tronKey = privateKeyAt(seed, PATHS.tron);
  const btcKey = privateKeyAt(seed, PATHS.btc);
  try {
    return { eth: ethAddressFromKey(ethKey), tron: tronAddressFromKey(tronKey), btc: btcAddressFromKey(btcKey) };
  } finally {
    wipe(ethKey, tronKey, btcKey);
  }
}

export function chainPrivateKey(seed: Uint8Array, chain: ChainId): Uint8Array {
  return privateKeyAt(seed, PATHS[chain]);
}
