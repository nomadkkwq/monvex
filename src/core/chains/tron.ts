import { ENV, TRON } from '@/config';
import { tronAddressFromKey } from '@/core/derive';
import { ChainError, type FeeEstimate, type Tx, type TxStatus } from '@/core/types';
import { fetchJson } from '@/services/http';
import { abiEncodeTransfer, signTxId, tronFromHex, verifyUnsignedTx, type ExpectedTx } from './tronTx';

const headers = (): Record<string, string> => ({
  'Content-Type': 'application/json',
  ...(ENV.trongridKey ? { 'TRON-PRO-API-KEY': ENV.trongridKey } : {}),
});

const post = <T>(path: string, body: object) => fetchJson<T>(TRON.api + path, { method: 'POST', headers: headers(), body: JSON.stringify(body) });
const get = <T>(path: string) => fetchJson<T>(TRON.api + path, { headers: headers() });

type Account = { address?: string; balance?: number };
type ConstantResult = { result?: { result?: boolean; message?: string }; constant_result?: string[]; energy_used?: number };
type Resources = { freeNetUsed?: number; freeNetLimit?: number; NetUsed?: number; NetLimit?: number; EnergyUsed?: number; EnergyLimit?: number };
type ChainParams = { chainParameter: { key: string; value?: number }[] };
type UnsignedTx = { txID: string; raw_data: object; raw_data_hex: string; visible?: boolean; Error?: string };
type BroadcastResult = { result?: boolean; txid?: string; code?: string; message?: string };

export async function getAccount(address: string): Promise<Account> {
  return post<Account>('/wallet/getaccount', { address, visible: true });
}

export async function getTrxBalance(address: string): Promise<bigint> {
  const acc = await getAccount(address);
  return BigInt(acc.balance ?? 0);
}

export async function getTrc20Balance(address: string, contract = TRON.usdtContract): Promise<bigint> {
  const res = await post<ConstantResult>('/wallet/triggerconstantcontract', {
    owner_address: address,
    contract_address: contract,
    function_selector: 'balanceOf(address)',
    parameter: abiEncodeTransfer(address, 0n).slice(0, 64),
    visible: true,
  });
  const hex = res.constant_result?.[0];
  if (!res.result?.result || hex === undefined) throw new ChainError('TRON_CALL_FAILED');
  return hex ? BigInt('0x' + hex) : 0n;
}

let paramsCache: { at: number; energyFee: bigint; bandwidthFee: bigint; activationFee: bigint } | null = null;

async function chainParams() {
  if (paramsCache && Date.now() - paramsCache.at < 10 * 60_000) return paramsCache;
  const res = await post<ChainParams>('/wallet/getchainparameters', {});
  const val = (key: string, fallback: number) => BigInt(res.chainParameter.find((p) => p.key === key)?.value ?? fallback);
  paramsCache = {
    at: Date.now(),
    energyFee: val('getEnergyFee', 420),
    bandwidthFee: val('getTransactionFee', 1000),
    activationFee: val('getCreateNewAccountFeeInSystemContract', 1_000_000) + val('getCreateAccountFee', 100_000),
  };
  return paramsCache;
}

async function resources(address: string) {
  const r = await post<Resources>('/wallet/getaccountresource', { address, visible: true });
  const bandwidth = BigInt(Math.max(0, (r.freeNetLimit ?? 0) - (r.freeNetUsed ?? 0)) + Math.max(0, (r.NetLimit ?? 0) - (r.NetUsed ?? 0)));
  const energy = BigInt(Math.max(0, (r.EnergyLimit ?? 0) - (r.EnergyUsed ?? 0)));
  return { bandwidth, energy };
}

async function isActivated(address: string) {
  const acc = await getAccount(address);
  return !!acc.address;
}

export async function estimateTrxFee(from: string, to: string | null): Promise<FeeEstimate> {
  const [params, res, activated] = await Promise.all([chainParams(), resources(from), to ? isActivated(to) : Promise.resolve(true)]);
  if (!activated) {
    return { fee: params.activationFee, feeAssetId: 'trx-nile', tron: { energy: 0n, bandwidth: TRON.trxTransferBytes, activation: true } };
  }
  const bwFee = res.bandwidth >= TRON.trxTransferBytes ? 0n : TRON.trxTransferBytes * params.bandwidthFee;
  return { fee: bwFee, feeAssetId: 'trx-nile', tron: { energy: 0n, bandwidth: TRON.trxTransferBytes, activation: false } };
}

export async function estimateUsdtFee(from: string, to: string | null, amount: bigint): Promise<FeeEstimate> {
  const [params, res] = await Promise.all([chainParams(), resources(from)]);
  let energy = TRON.defaultUsdtEnergy;
  if (to) {
    try {
      const sim = await post<ConstantResult>('/wallet/triggerconstantcontract', {
        owner_address: from,
        contract_address: TRON.usdtContract,
        function_selector: 'transfer(address,uint256)',
        parameter: abiEncodeTransfer(to, amount),
        visible: true,
      });
      if (sim.result?.result && sim.energy_used) energy = BigInt(sim.energy_used);
      else {
        const toBalance = await getTrc20Balance(to).catch(() => 0n);
        energy = toBalance > 0n ? TRON.defaultUsdtEnergy : TRON.newHolderUsdtEnergy;
      }
    } catch {
      energy = TRON.newHolderUsdtEnergy;
    }
  } else {
    energy = TRON.newHolderUsdtEnergy;
  }
  energy = (energy * 110n) / 100n;
  const energyToBuy = energy > res.energy ? energy - res.energy : 0n;
  const bwFee = res.bandwidth >= TRON.trc20TransferBytes ? 0n : TRON.trc20TransferBytes * params.bandwidthFee;
  return { fee: energyToBuy * params.energyFee + bwFee, feeAssetId: 'trx-nile', tron: { energy, bandwidth: TRON.trc20TransferBytes, activation: false } };
}

async function signAndBroadcast(tx: UnsignedTx, expected: ExpectedTx, privateKey: Uint8Array): Promise<string> {
  if (!tx.txID || !tx.raw_data_hex) throw new ChainError('TRON_BUILD_FAILED', tx.Error);
  verifyUnsignedTx(tx.txID, tx.raw_data_hex, expected);
  const signature = signTxId(tx.txID, privateKey);
  const res = await post<BroadcastResult>('/wallet/broadcasttransaction', { ...tx, signature: [signature] });
  if (!res.result) throw new ChainError(res.code ?? 'BROADCAST_FAILED', decodeMessage(res.message));
  return tx.txID;
}

function decodeMessage(hex?: string) {
  if (!hex) return undefined;
  if (!/^[0-9a-fA-F]+$/.test(hex)) return hex;
  try {
    return decodeURIComponent(hex.replace(/(..)/g, '%$1'));
  } catch {
    return hex;
  }
}

export async function sendTrx(privateKey: Uint8Array, from: string, to: string, amount: bigint): Promise<string> {
  if (tronAddressFromKey(privateKey) !== from) throw new ChainError('KEY_MISMATCH');
  const tx = await post<UnsignedTx>('/wallet/createtransaction', { owner_address: from, to_address: to, amount: Number(amount), visible: true });
  return signAndBroadcast(tx, { kind: 'trx', owner: from, to, amount }, privateKey);
}

export async function sendUsdt(privateKey: Uint8Array, from: string, to: string, amount: bigint): Promise<string> {
  if (tronAddressFromKey(privateKey) !== from) throw new ChainError('KEY_MISMATCH');
  const res = await post<{ result?: { result?: boolean; message?: string }; transaction?: UnsignedTx }>('/wallet/triggersmartcontract', {
    owner_address: from,
    contract_address: TRON.usdtContract,
    function_selector: 'transfer(address,uint256)',
    parameter: abiEncodeTransfer(to, amount),
    fee_limit: Number(TRON.feeLimitSun),
    call_value: 0,
    visible: true,
  });
  if (!res.result?.result || !res.transaction) throw new ChainError('TRON_BUILD_FAILED', decodeMessage(res.result?.message));
  return signAndBroadcast(res.transaction, { kind: 'trc20', owner: from, contract: TRON.usdtContract, to, amount }, privateKey);
}

export async function getTxStatus(txid: string): Promise<TxStatus> {
  const info = await post<{ id?: string; blockNumber?: number; result?: string; receipt?: { result?: string } }>('/wallet/gettransactioninfobyid', { value: txid });
  if (!info.id || !info.blockNumber) return 'pending';
  if (info.result === 'FAILED') return 'failed';
  if (info.receipt?.result && info.receipt.result !== 'SUCCESS') return 'failed';
  return 'confirmed';
}

type V1Tx = {
  txID: string;
  block_timestamp: number;
  ret?: { contractRet?: string; fee?: number }[];
  raw_data: { contract: { type: string; parameter: { value: { amount?: number; owner_address?: string; to_address?: string } } }[] };
};
type V1Trc20 = { transaction_id: string; from: string; to: string; value: string; block_timestamp: number; token_info?: { address?: string } };

const toBase58 = (a?: string) => (!a ? '' : a.startsWith('T') ? a : tronFromHex(a));

export async function getTrxHistory(address: string): Promise<Tx[]> {
  const res = await get<{ data?: V1Tx[]; success?: boolean }>(`/v1/accounts/${address}/transactions?limit=50&search_internal=false`);
  if (!res.success && !res.data) throw new ChainError('HISTORY_UNAVAILABLE');
  const out: Tx[] = [];
  for (const t of res.data ?? []) {
    const c = t.raw_data?.contract?.[0];
    if (!c || c.type !== 'TransferContract') continue;
    const from = toBase58(c.parameter.value.owner_address);
    const to = toBase58(c.parameter.value.to_address);
    const direction = from === address && to === address ? 'self' : from === address ? 'out' : 'in';
    const ok = (t.ret?.[0]?.contractRet ?? 'SUCCESS') === 'SUCCESS';
    out.push({
      hash: t.txID,
      assetId: 'trx-nile',
      direction,
      raw: String(c.parameter.value.amount ?? 0),
      counterparty: direction === 'in' ? from : to,
      timestamp: t.block_timestamp,
      status: ok ? 'confirmed' : 'failed',
      fee: t.ret?.[0]?.fee !== undefined ? String(t.ret[0].fee) : undefined,
    });
  }
  return out;
}

export async function getUsdtHistory(address: string): Promise<Tx[]> {
  const res = await get<{ data?: V1Trc20[]; success?: boolean }>(
    `/v1/accounts/${address}/transactions/trc20?limit=50&contract_address=${TRON.usdtContract}`,
  );
  if (!res.success && !res.data) throw new ChainError('HISTORY_UNAVAILABLE');
  return (res.data ?? [])
    .filter((t) => !t.token_info?.address || t.token_info.address === TRON.usdtContract)
    .map((t) => {
      const direction = t.from === address && t.to === address ? 'self' : t.from === address ? 'out' : 'in';
      return {
        hash: t.transaction_id,
        assetId: 'usdt-nile' as const,
        direction,
        raw: t.value,
        counterparty: direction === 'in' ? t.from : t.to,
        timestamp: t.block_timestamp,
        status: 'confirmed' as const,
      };
    });
}
