import type { AssetId } from '@/config';

export type TxStatus = 'pending' | 'confirmed' | 'failed';
export type TxDirection = 'in' | 'out' | 'self';

export type Tx = {
  hash: string;
  assetId: AssetId;
  direction: TxDirection;
  raw: string;
  counterparty: string;
  timestamp: number;
  status: TxStatus;
  fee?: string;
  feeAssetId?: AssetId;
  local?: boolean;
  mode?: 'DEMO' | 'TESTNET' | 'PRODUCTION';
};

export type FeeEstimate = {
  fee: bigint;
  feeAssetId: AssetId;
  eth?: { gasLimit: bigint; maxFeePerGas: bigint; maxPriorityFeePerGas: bigint };
  tron?: { energy: bigint; bandwidth: bigint; activation: boolean };
};

export class ChainError extends Error {
  constructor(
    public code: string,
    message?: string,
  ) {
    super(message ?? code);
  }
}
