import { sha256 } from '@noble/hashes/sha2.js';
import { secp256k1 } from '@noble/curves/secp256k1.js';
import { TRON } from '@/config';
import { base58check } from '@/core/derive';
import { bytesToHex, concatBytes, hexToBytes } from '@/core/bytes';
import { constantTimeEqual } from '@/core/random';
import { ChainError } from '@/core/types';

type Field = { no: number; wire: number; varint?: bigint; bytes?: Uint8Array };

function readVarint(buf: Uint8Array, pos: number): [bigint, number] {
  let result = 0n;
  let shift = 0n;
  for (let i = 0; i < 10; i++) {
    if (pos >= buf.length) throw new ChainError('TX_DECODE');
    const b = buf[pos++];
    result |= BigInt(b & 0x7f) << shift;
    if ((b & 0x80) === 0) return [result, pos];
    shift += 7n;
  }
  throw new ChainError('TX_DECODE');
}

export function decodeProto(buf: Uint8Array): Field[] {
  const fields: Field[] = [];
  let pos = 0;
  while (pos < buf.length) {
    const [key, p1] = readVarint(buf, pos);
    pos = p1;
    const no = Number(key >> 3n);
    const wire = Number(key & 7n);
    if (wire === 0) {
      const [v, p2] = readVarint(buf, pos);
      pos = p2;
      fields.push({ no, wire, varint: v });
    } else if (wire === 2) {
      const [len, p2] = readVarint(buf, pos);
      const end = p2 + Number(len);
      if (end > buf.length) throw new ChainError('TX_DECODE');
      fields.push({ no, wire, bytes: buf.subarray(p2, end) });
      pos = end;
    } else if (wire === 1) {
      pos += 8;
      fields.push({ no, wire });
    } else if (wire === 5) {
      pos += 4;
      fields.push({ no, wire });
    } else {
      throw new ChainError('TX_DECODE');
    }
  }
  return fields;
}

const VARINT = 0;
const BYTES = 2;

// Protobuf readers take the last of a repeated field and skip unknown ones, so a node could show us the right
// recipient first and the network another one after it. Anything repeated or not expected is refused.
function strictMessage(buf: Uint8Array, allowed: Record<number, number | undefined>): Map<number, Field> {
  const out = new Map<number, Field>();
  for (const f of decodeProto(buf)) {
    if (allowed[f.no] !== f.wire || out.has(f.no)) throw new ChainError('TX_UNEXPECTED');
    out.set(f.no, f);
  }
  return out;
}

export const tronToHex = (address: string) => bytesToHex(base58check.decode(address));
export const tronFromHex = (hex: string) => base58check.encode(hexToBytes(hex));
const addrBytes = (address: string) => base58check.decode(address);

export function abiEncodeTransfer(to: string, amount: bigint): string {
  const addr = tronToHex(to).slice(2).padStart(64, '0');
  const value = amount.toString(16).padStart(64, '0');
  return addr + value;
}

export const TRANSFER_SELECTOR = 'a9059cbb';

export type ExpectedTx =
  | { kind: 'trx'; owner: string; to: string; amount: bigint }
  | { kind: 'trc20'; owner: string; contract: string; to: string; amount: bigint };

export function verifyUnsignedTx(txID: string, rawHex: string, expected: ExpectedTx, now = Date.now()) {
  const raw = hexToBytes(rawHex);
  const id = hexToBytes(txID);
  if (!constantTimeEqual(sha256(raw), id)) throw new ChainError('TX_HASH_MISMATCH');
  const isCall = expected.kind === 'trc20';
  // ref_block_bytes, ref_block_num, ref_block_hash, expiration, contract, timestamp; fee_limit only for contract calls.
  const top = strictMessage(raw, { 1: BYTES, 3: VARINT, 4: BYTES, 8: VARINT, 11: BYTES, 14: VARINT, ...(isCall ? { 18: VARINT } : {}) });
  const contractBytes = top.get(11)?.bytes;
  if (!contractBytes) throw new ChainError('TX_UNEXPECTED');
  const expiration = top.get(8)?.varint;
  if (expiration === undefined || Number(expiration) < now - 60_000 || Number(expiration) > now + TRON.txExpirationMaxMs) {
    throw new ChainError('TX_EXPIRATION');
  }
  const contract = strictMessage(contractBytes, { 1: VARINT, 2: BYTES });
  const type = Number(contract.get(1)?.varint ?? -1n);
  const anyBytes = contract.get(2)?.bytes;
  if (!anyBytes) throw new ChainError('TX_UNEXPECTED');
  const value = strictMessage(anyBytes, { 1: BYTES, 2: BYTES }).get(2)?.bytes;
  if (!value) throw new ChainError('TX_UNEXPECTED');
  const params = strictMessage(value, { 1: BYTES, 2: BYTES, 3: VARINT, ...(isCall ? { 4: BYTES } : {}) });
  const bytesOf = (no: number) => params.get(no)?.bytes ?? new Uint8Array();
  const intOf = (no: number) => params.get(no)?.varint ?? 0n;

  if (!constantTimeEqual(bytesOf(1), addrBytes(expected.owner))) throw new ChainError('TX_UNEXPECTED');
  if (expected.kind === 'trx') {
    if (type !== 1) throw new ChainError('TX_UNEXPECTED');
    if (!constantTimeEqual(bytesOf(2), addrBytes(expected.to))) throw new ChainError('TX_UNEXPECTED');
    if (intOf(3) !== expected.amount) throw new ChainError('TX_UNEXPECTED');
    return;
  }
  if (type !== 31) throw new ChainError('TX_UNEXPECTED');
  if (!constantTimeEqual(bytesOf(2), addrBytes(expected.contract))) throw new ChainError('TX_UNEXPECTED');
  if (intOf(3) !== 0n) throw new ChainError('TX_UNEXPECTED');
  const data = bytesToHex(bytesOf(4));
  if (data !== TRANSFER_SELECTOR + abiEncodeTransfer(expected.to, expected.amount)) throw new ChainError('TX_UNEXPECTED');
  const feeLimit = top.get(18)?.varint ?? 0n;
  if (feeLimit > TRON.feeLimitSun) throw new ChainError('TX_FEE_LIMIT');
}

export function signTxId(txID: string, privateKey: Uint8Array): string {
  const sig = secp256k1.sign(hexToBytes(txID), privateKey, { prehash: false, format: 'recovered' });
  const recovery = sig[0];
  return bytesToHex(concatBytes(sig.subarray(1, 65), Uint8Array.of(recovery + 27)));
}
