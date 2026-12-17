import { BTC } from '@/config';
import type { Tx } from '@/core/types';
import { fetchJson, firstOk } from '@/services/http';

type AddressInfo = { chain_stats: { funded_txo_sum: number; spent_txo_sum: number }; mempool_stats: { funded_txo_sum: number; spent_txo_sum: number } };
type MempoolTx = {
  txid: string;
  status: { confirmed: boolean; block_time?: number };
  vin: { prevout?: { scriptpubkey_address?: string; value: number } }[];
  vout: { scriptpubkey_address?: string; value: number }[];
  fee?: number;
};

export async function getBalance(address: string): Promise<bigint> {
  const info = await firstOk(BTC.apis, (base) => fetchJson<AddressInfo>(`${base}/address/${address}`));
  const c = info.chain_stats;
  const m = info.mempool_stats;
  return BigInt(c.funded_txo_sum - c.spent_txo_sum + m.funded_txo_sum - m.spent_txo_sum);
}

export async function getHistory(address: string): Promise<Tx[]> {
  const txs = await firstOk(BTC.apis, (base) => fetchJson<MempoolTx[]>(`${base}/address/${address}/txs`));
  return txs.map((t) => {
    const spent = t.vin.reduce((s, i) => s + (i.prevout?.scriptpubkey_address === address ? i.prevout.value : 0), 0);
    const received = t.vout.reduce((s, o) => s + (o.scriptpubkey_address === address ? o.value : 0), 0);
    const net = received - spent;
    const direction = net >= 0 ? 'in' : 'out';
    const counterparty =
      direction === 'in'
        ? (t.vin.find((i) => i.prevout?.scriptpubkey_address && i.prevout.scriptpubkey_address !== address)?.prevout?.scriptpubkey_address ?? '')
        : (t.vout.find((o) => o.scriptpubkey_address && o.scriptpubkey_address !== address)?.scriptpubkey_address ?? '');
    return {
      hash: t.txid,
      assetId: 'btc-testnet' as const,
      direction,
      raw: String(Math.abs(direction === 'out' ? net + (t.fee ?? 0) : net)),
      counterparty,
      timestamp: t.status.block_time ? t.status.block_time * 1000 : Date.now(),
      status: t.status.confirmed ? 'confirmed' : 'pending',
      fee: t.fee !== undefined ? String(t.fee) : undefined,
    } satisfies Tx;
  });
}
