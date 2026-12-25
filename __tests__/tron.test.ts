import { sha256 } from '@noble/hashes/sha2.js';
import { secp256k1 } from '@noble/curves/secp256k1.js';
import { keccak_256 } from '@noble/hashes/sha3.js';
import { TRON } from '@/config';
import { bytesToHex, concatBytes, hexToBytes } from '@/core/bytes';
import { base58check, privateKeyAt, seedFromMnemonic, tronAddressFromKey } from '@/core/derive';
import { PATHS } from '@/config';
import { TRANSFER_SELECTOR, abiEncodeTransfer, signTxId, tronToHex, verifyUnsignedTx } from '@/core/chains/tronTx';

const varint = (n: bigint) => {
  const out: number[] = [];
  do {
    let b = Number(n & 0x7fn);
    n >>= 7n;
    if (n) b |= 0x80;
    out.push(b);
  } while (n);
  return Uint8Array.from(out);
};
const field = (no: number, bytes: Uint8Array) => concatBytes(varint(BigInt((no << 3) | 2)), varint(BigInt(bytes.length)), bytes);
const vfield = (no: number, v: bigint) => concatBytes(varint(BigInt(no << 3)), varint(v));
const utf8 = (s: string) => new TextEncoder().encode(s);

function rawTx(type: number, typeUrl: string, params: Uint8Array, expiration: number, feeLimit?: bigint) {
  const any = concatBytes(field(1, utf8(typeUrl)), field(2, params));
  const contract = concatBytes(vfield(1, BigInt(type)), field(2, any));
  return concatBytes(field(1, hexToBytes('abcd')), field(4, hexToBytes('0011223344556677')), vfield(8, BigInt(expiration)), field(11, contract), vfield(14, BigInt(expiration - 60000)), ...(feeLimit ? [vfield(18, feeLimit)] : []));
}

const OWNER = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const TO = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';
const addr = (a: string) => base58check.decode(a);

describe('tron tx verification', () => {
  const now = 1_700_000_000_000;
  const exp = now + 60_000;

  test('accepts the expected TRX transfer', () => {
    const raw = rawTx(1, 'type.googleapis.com/protocol.TransferContract', concatBytes(field(1, addr(OWNER)), field(2, addr(TO)), vfield(3, 1_500_000n)), exp);
    const id = bytesToHex(sha256(raw));
    expect(() => verifyUnsignedTx(id, bytesToHex(raw), { kind: 'trx', owner: OWNER, to: TO, amount: 1_500_000n }, now)).not.toThrow();
  });

  test('rejects a swapped recipient, a changed amount and a wrong txID', () => {
    const raw = rawTx(1, 'x', concatBytes(field(1, addr(OWNER)), field(2, addr(OWNER)), vfield(3, 1_500_000n)), exp);
    const id = bytesToHex(sha256(raw));
    expect(() => verifyUnsignedTx(id, bytesToHex(raw), { kind: 'trx', owner: OWNER, to: TO, amount: 1_500_000n }, now)).toThrow('TX_UNEXPECTED');
    expect(() => verifyUnsignedTx(id, bytesToHex(raw), { kind: 'trx', owner: OWNER, to: OWNER, amount: 2n }, now)).toThrow('TX_UNEXPECTED');
    expect(() => verifyUnsignedTx('00'.repeat(32), bytesToHex(raw), { kind: 'trx', owner: OWNER, to: OWNER, amount: 1_500_000n }, now)).toThrow('TX_HASH_MISMATCH');
  });

  test('verifies a TRC-20 transfer including data and fee limit', () => {
    const data = hexToBytes(TRANSFER_SELECTOR + abiEncodeTransfer(OWNER, 10_000_000n));
    const params = concatBytes(field(1, addr(OWNER)), field(2, addr(TRON.usdtContract)), field(4, data));
    const ok = rawTx(31, 'type.googleapis.com/protocol.TriggerSmartContract', params, exp, 50_000_000n);
    expect(() => verifyUnsignedTx(bytesToHex(sha256(ok)), bytesToHex(ok), { kind: 'trc20', owner: OWNER, contract: TRON.usdtContract, to: OWNER, amount: 10_000_000n }, now)).not.toThrow();
    const greedy = rawTx(31, 'x', params, exp, 5_000_000_000n);
    expect(() => verifyUnsignedTx(bytesToHex(sha256(greedy)), bytesToHex(greedy), { kind: 'trc20', owner: OWNER, contract: TRON.usdtContract, to: OWNER, amount: 10_000_000n }, now)).toThrow('TX_FEE_LIMIT');
  });

  test('rejects repeated and unknown fields: the network uses the last value, not the first', () => {
    const good = concatBytes(field(1, addr(OWNER)), field(2, addr(TO)), vfield(3, 1_500_000n));
    const extras = [field(2, addr(OWNER)), vfield(3, 999_000_000n), field(1, addr(TO)), vfield(4, 1n)];
    for (const extra of extras) {
      const raw = rawTx(1, 'type.googleapis.com/protocol.TransferContract', concatBytes(good, extra), exp);
      expect(() => verifyUnsignedTx(bytesToHex(sha256(raw)), bytesToHex(raw), { kind: 'trx', owner: OWNER, to: TO, amount: 1_500_000n }, now)).toThrow('TX_UNEXPECTED');
    }
    const memo = concatBytes(rawTx(1, 'type.googleapis.com/protocol.TransferContract', good, exp), field(10, utf8('memo')));
    expect(() => verifyUnsignedTx(bytesToHex(sha256(memo)), bytesToHex(memo), { kind: 'trx', owner: OWNER, to: TO, amount: 1_500_000n }, now)).toThrow('TX_UNEXPECTED');
  });

  test('rejects expired transactions', () => {
    const raw = rawTx(1, 'x', concatBytes(field(1, addr(OWNER)), field(2, addr(TO)), vfield(3, 1n)), now - 10 * 60_000);
    expect(() => verifyUnsignedTx(bytesToHex(sha256(raw)), bytesToHex(raw), { kind: 'trx', owner: OWNER, to: TO, amount: 1n }, now)).toThrow('TX_EXPIRATION');
  });

  test('signature recovers to the owner address (r||s||v, v=27/28)', async () => {
    const seed = await seedFromMnemonic('abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about');
    const key = privateKeyAt(seed, PATHS.tron);
    const txId = bytesToHex(sha256(utf8('demo')));
    const sigHex = signTxId(txId, key);
    expect(sigHex).toHaveLength(130);
    const sig = hexToBytes(sigHex);
    const v = sig[64];
    expect([27, 28]).toContain(v);
    const recovered = secp256k1.recoverPublicKey(concatBytes(Uint8Array.of(v - 27), sig.subarray(0, 64)), hexToBytes(txId), { prehash: false });
    const pub = secp256k1.Point.fromBytes(recovered).toBytes(false);
    const address = base58check.encode(concatBytes(Uint8Array.of(0x41), keccak_256(pub.subarray(1)).subarray(12)));
    expect(address).toBe(tronAddressFromKey(key));
    expect(tronToHex(OWNER)).toMatch(/^41[0-9a-f]{40}$/);
  });
});
