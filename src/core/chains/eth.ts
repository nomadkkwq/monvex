import { JsonRpcProvider, Network, Transaction, Wallet, type TransactionRequest } from 'ethers';
import { ENV, ETH } from '@/config';
import { bytesToHex } from '@/core/bytes';
import { ChainError, type FeeEstimate, type Tx, type TxStatus } from '@/core/types';
import { fetchJson, firstOk } from '@/services/http';

const network = Network.from(ETH.chainId);
const providers = new Map<string, JsonRpcProvider>();

function provider(url: string) {
  let p = providers.get(url);
  if (!p) {
    p = new JsonRpcProvider(url, network, { staticNetwork: network, batchMaxCount: 1 });
    providers.set(url, p);
  }
  return p;
}

const withRpc = <T>(fn: (p: JsonRpcProvider) => Promise<T>) => firstOk(ETH.rpcUrls, (url) => fn(provider(url)));

export async function getBalance(address: string): Promise<bigint> {
  return withRpc((p) => p.getBalance(address));
}

export async function estimateFee(from: string, to: string | null, value: bigint): Promise<FeeEstimate> {
  return withRpc(async (p) => {
    const data = await p.getFeeData();
    const maxPriorityFeePerGas = data.maxPriorityFeePerGas ?? 1_000_000_000n;
    const maxFeePerGas = data.maxFeePerGas ?? (data.gasPrice ?? 0n) + maxPriorityFeePerGas;
    let gasLimit = ETH.gasLimitTransfer;
    if (to) {
      try {
        const est = await p.estimateGas({ from, to, value });
        gasLimit = est > gasLimit ? est : gasLimit;
      } catch {
        gasLimit = ETH.gasLimitTransfer;
      }
    }
    return { fee: gasLimit * maxFeePerGas, feeAssetId: 'eth-sepolia', eth: { gasLimit, maxFeePerGas, maxPriorityFeePerGas } };
  });
}

export async function send(privateKey: Uint8Array, from: string, to: string, value: bigint, fee: FeeEstimate): Promise<string> {
  if (!fee.eth) throw new ChainError('FEE_MISSING');
  const wallet = new Wallet('0x' + bytesToHex(privateKey));
  if (wallet.address.toLowerCase() !== from.toLowerCase()) throw new ChainError('KEY_MISMATCH');
  const nonce = await withRpc((p) => p.getTransactionCount(from, 'pending'));
  const tx: TransactionRequest = {
    type: 2,
    chainId: ETH.chainId,
    nonce,
    to,
    value,
    gasLimit: fee.eth.gasLimit,
    maxFeePerGas: fee.eth.maxFeePerGas,
    maxPriorityFeePerGas: fee.eth.maxPriorityFeePerGas,
  };
  const signed = await wallet.signTransaction(tx);
  const hash = Transaction.from(signed).hash!;
  try {
    await withRpc((p) => p.broadcastTransaction(signed));
  } catch (e) {
    const msg = String((e as { message?: string })?.message ?? '').toLowerCase();
    if (msg.includes('already known') || msg.includes('known transaction')) return hash;
    const code = (e as { code?: string })?.code;
    throw new ChainError(code === 'INSUFFICIENT_FUNDS' ? 'INSUFFICIENT_FUNDS' : code === 'NETWORK_ERROR' ? 'NETWORK' : 'BROADCAST_FAILED');
  }
  return hash;
}

export async function getTxStatus(hash: string): Promise<TxStatus> {
  return withRpc(async (p) => {
    const r = await p.getTransactionReceipt(hash);
    if (!r) return 'pending';
    return r.status === 1 ? 'confirmed' : 'failed';
  });
}

type ScanTx = { hash: string; from: string; to: string; value: string; timeStamp: string; isError?: string; txreceipt_status?: string; gasUsed?: string; gasPrice?: string };
type ScanResponse = { status: string; message: string; result: ScanTx[] | string };

function historyUrls(address: string): string[] {
  const q = `module=account&action=txlist&address=${address}&startblock=0&endblock=99999999&page=1&offset=50&sort=desc`;
  const urls: string[] = [];
  if (ENV.etherscanKey) urls.push(`${ETH.etherscanApi}?chainid=${ETH.chainId}&${q}&apikey=${ENV.etherscanKey}`);
  urls.push(`https://eth-sepolia.blockscout.com/api?${q}`);
  return urls;
}

export async function getHistory(address: string): Promise<Tx[]> {
  const me = address.toLowerCase();
  const res = await firstOk(historyUrls(address), async (url) => {
    const r = await fetchJson<ScanResponse>(url);
    if (!Array.isArray(r.result)) {
      if (r.message?.startsWith('No transactions')) return { ...r, result: [] as ScanTx[] };
      throw new ChainError('HISTORY_UNAVAILABLE');
    }
    return r;
  });
  return (res.result as ScanTx[]).map((t) => {
    const from = t.from.toLowerCase();
    const to = (t.to ?? '').toLowerCase();
    const direction = from === me && to === me ? 'self' : from === me ? 'out' : 'in';
    const failed = t.isError === '1' || t.txreceipt_status === '0';
    return {
      hash: t.hash,
      assetId: 'eth-sepolia' as const,
      direction,
      raw: t.value,
      counterparty: direction === 'in' ? t.from : t.to,
      timestamp: Number(t.timeStamp) * 1000,
      status: failed ? 'failed' : 'confirmed',
      fee: t.gasUsed && t.gasPrice ? (BigInt(t.gasUsed) * BigInt(t.gasPrice)).toString() : undefined,
    } satisfies Tx;
  });
}
