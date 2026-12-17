import { getAsset, type AssetId } from '@/config';
import { fromBaseUnits, toBaseUnits } from '@/core/amount';
import { priceOf } from './fx';
import type { PriceData } from './prices';

export const SWAP_FEE_BPS = 50n;

export type SwapQuote = {
  from: AssetId;
  to: AssetId;
  give: bigint;
  fee: bigint;
  receive: bigint;
  rate: number;
};

export type SwapQuoteError = 'SAME_ASSET' | 'NO_PRICE' | 'BAD_AMOUNT' | 'TOO_SMALL';

export function quoteSwap(from: AssetId, to: AssetId, give: bigint, prices: PriceData | null): SwapQuote | SwapQuoteError {
  if (from === to) return 'SAME_ASSET';
  if (give <= 0n) return 'BAD_AMOUNT';
  const pFrom = priceOf(from, prices, 'USD');
  const pTo = priceOf(to, prices, 'USD');
  if (!pFrom || !pTo) return 'NO_PRICE';
  const fromAsset = getAsset(from)!;
  const toAsset = getAsset(to)!;
  const fee = (give * SWAP_FEE_BPS) / 10_000n;
  const rate = pFrom / pTo;
  const value = Number(fromBaseUnits(give - fee, fromAsset.decimals)) * rate;
  const digits = Math.min(toAsset.decimals, 8);
  const receive = toBaseUnits(value.toFixed(digits), toAsset.decimals);
  if (receive <= 0n) return 'TOO_SMALL';
  return { from, to, give, fee, receive, rate };
}
