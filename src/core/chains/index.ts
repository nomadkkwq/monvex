import { getAsset, type AssetId } from '@/config';
import type { Addresses } from '@/core/derive';
import { ChainError, type FeeEstimate, type Tx, type TxStatus } from '@/core/types';
import { DEMO_LEDGER } from '@/demo/device';
import { ledgerBalance, ledgerEstimateFee, ledgerHistory, ledgerSend, ledgerTxStatus } from '@/demo/ledger';
import { withPrivateKey } from '@/security/vault';
import * as btc from './btc';
import * as eth from './eth';
import * as tron from './tron';

export function addressFor(assetId: AssetId, addresses: Addresses): string {
  const chain = getAsset(assetId)!.chain;
  return addresses[chain];
}

export async function getBalance(assetId: AssetId, address: string): Promise<bigint> {
  if (DEMO_LEDGER) return ledgerBalance(assetId, address);
  switch (assetId) {
    case 'eth-sepolia':
      return eth.getBalance(address);
    case 'trx-nile':
      return tron.getTrxBalance(address);
    case 'usdt-nile':
      return tron.getTrc20Balance(address);
    case 'btc-testnet':
      return btc.getBalance(address);
    default:
      throw new ChainError('UNSUPPORTED');
  }
}

export async function getHistory(assetId: AssetId, address: string): Promise<Tx[]> {
  if (DEMO_LEDGER) return ledgerHistory(assetId, address);
  switch (assetId) {
    case 'eth-sepolia':
      return eth.getHistory(address);
    case 'trx-nile':
      return tron.getTrxHistory(address);
    case 'usdt-nile':
      return tron.getUsdtHistory(address);
    case 'btc-testnet':
      return btc.getHistory(address);
    default:
      throw new ChainError('UNSUPPORTED');
  }
}

export async function estimateFee(assetId: AssetId, from: string, to: string | null, amount: bigint): Promise<FeeEstimate> {
  if (DEMO_LEDGER) return ledgerEstimateFee(assetId, to);
  switch (assetId) {
    case 'eth-sepolia':
      return eth.estimateFee(from, to, amount);
    case 'trx-nile':
      return tron.estimateTrxFee(from, to);
    case 'usdt-nile':
      return tron.estimateUsdtFee(from, to, amount);
    default:
      throw new ChainError('UNSUPPORTED');
  }
}

export async function sendAsset(assetId: AssetId, from: string, to: string, amount: bigint, fee: FeeEstimate): Promise<string> {
  const asset = getAsset(assetId);
  if (!asset?.canSend) throw new ChainError('UNSUPPORTED');
  if (DEMO_LEDGER) return withPrivateKey(asset.chain, async () => ledgerSend(assetId, from, to, amount, fee));
  return withPrivateKey(asset.chain, async (key) => {
    if (assetId === 'eth-sepolia') return eth.send(key, from, to, amount, fee);
    if (assetId === 'trx-nile') return tron.sendTrx(key, from, to, amount);
    if (assetId === 'usdt-nile') return tron.sendUsdt(key, from, to, amount);
    throw new ChainError('UNSUPPORTED');
  });
}

export async function getTxStatus(assetId: AssetId, hash: string): Promise<TxStatus> {
  if (DEMO_LEDGER) return ledgerTxStatus(hash);
  const chain = getAsset(assetId)!.chain;
  if (chain === 'eth') return eth.getTxStatus(hash);
  if (chain === 'tron') return tron.getTxStatus(hash);
  return 'pending';
}
