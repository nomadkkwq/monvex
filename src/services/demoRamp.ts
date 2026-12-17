import { RAMP, getAsset, type AssetId, type Fiat } from '@/config';
import { toBaseUnits } from '@/core/amount';
import { addressFor } from '@/core/chains';
import { randomInt } from '@/core/random';
import { isDemo } from '@/env/mode';
import { ledgerRamp } from '@/demo/ledger';
import { useNotifications } from '@/store/notifications';
import { useWallet } from '@/store/wallet';
import { priceOf, usdTo } from './fx';
import type { PriceData } from './prices';

export type PaymentMethod = 'apple_pay' | 'google_pay' | 'card';

export type BuyQuote = {
  kind: 'buy';
  assetId: AssetId;
  fiat: Fiat;
  fiatAmount: number;
  rate: number;
  providerFee: number;
  networkFee: number;
  cryptoAmount: number;
  expiresAt: number;
};

export type SellQuote = {
  kind: 'sell';
  assetId: AssetId;
  fiat: Fiat;
  cryptoAmount: number;
  rate: number;
  providerFee: number;
  networkFee: number;
  fiatAmount: number;
  expiresAt: number;
};

export type QuoteError = 'NO_PRICE' | 'BELOW_MIN' | 'ABOVE_MAX' | 'INVALID_AMOUNT';

export type RampResult = { status: 'demo_completed'; id: string; charged: false; delivered: boolean };

export type QuoteRequest =
  | { kind: 'buy'; assetId: AssetId; fiat: Fiat; fiatAmount: number }
  | { kind: 'sell'; assetId: AssetId; fiat: Fiat; cryptoAmount: number };

export interface RampProvider {
  readonly id: string;
  readonly isDemo: boolean;
  limits(fiat: Fiat, prices: PriceData | null): { min: number; max: number } | null;
  getQuote(req: QuoteRequest, prices: PriceData | null): Promise<BuyQuote | SellQuote>;
  startPurchase(quote: BuyQuote, method: PaymentMethod): Promise<RampResult>;
  startSale(quote: SellQuote, payout: { cardLast4: string }): Promise<RampResult>;
}

export class RampQuoteError extends Error {
  constructor(public code: QuoteError) {
    super(code);
  }
}

const round = (v: number, d: number) => Math.round(v * 10 ** d) / 10 ** d;
const delay = (ms: number) => new Promise((r) => setTimeout(r, ms));
const demoId = () => 'DEMO-' + Array.from({ length: 8 }, () => '0123456789ABCDEF'[randomInt(16)]).join('');

export function luhnValid(cardNumber: string): boolean {
  const digits = cardNumber.replace(/\D/g, '');
  if (digits.length < 13 || digits.length > 19) return false;
  let sum = 0;
  for (let i = 0; i < digits.length; i++) {
    let d = Number(digits[digits.length - 1 - i]);
    if (i % 2 === 1) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    sum += d;
  }
  return sum % 10 === 0;
}

export function formatCardInput(text: string): string {
  return text
    .replace(/\D/g, '')
    .slice(0, 19)
    .replace(/(\d{4})(?=\d)/g, '$1 ');
}

export const demoRamp: RampProvider = {
  id: 'demo',
  isDemo: true,

  limits(fiat, prices) {
    const k = usdTo(fiat, prices);
    if (k === null) return null;
    return { min: round(RAMP.minUsd * k, 2), max: round(RAMP.maxUsd * k, 2) };
  },

  async getQuote(req, prices) {
    const rate = priceOf(req.assetId, prices, req.fiat);
    const k = usdTo(req.fiat, prices);
    if (rate === null || k === null) throw new RampQuoteError('NO_PRICE');
    const networkFee = round(RAMP.networkFeeUsd[req.assetId] * k, 2);
    const decimals = Math.min(getAsset(req.assetId)!.decimals, 8);
    const expiresAt = Date.now() + RAMP.quoteTtlSec * 1000;
    if (req.kind === 'buy') {
      if (!(req.fiatAmount > 0)) throw new RampQuoteError('INVALID_AMOUNT');
      const lim = this.limits(req.fiat, prices)!;
      if (req.fiatAmount < lim.min) throw new RampQuoteError('BELOW_MIN');
      if (req.fiatAmount > lim.max) throw new RampQuoteError('ABOVE_MAX');
      const providerFee = round((req.fiatAmount * RAMP.providerFeePct) / 100, 2);
      const net = Math.max(0, req.fiatAmount - providerFee - networkFee);
      return { kind: 'buy', assetId: req.assetId, fiat: req.fiat, fiatAmount: req.fiatAmount, rate, providerFee, networkFee, cryptoAmount: round(net / rate, decimals), expiresAt };
    }
    if (!(req.cryptoAmount > 0)) throw new RampQuoteError('INVALID_AMOUNT');
    const gross = req.cryptoAmount * rate;
    const lim = this.limits(req.fiat, prices)!;
    if (gross < lim.min) throw new RampQuoteError('BELOW_MIN');
    if (gross > lim.max) throw new RampQuoteError('ABOVE_MAX');
    const providerFee = round((gross * RAMP.providerFeePct) / 100, 2);
    return { kind: 'sell', assetId: req.assetId, fiat: req.fiat, cryptoAmount: req.cryptoAmount, rate, providerFee, networkFee, fiatAmount: round(Math.max(0, gross - providerFee - networkFee), 2), expiresAt };
  },

  async startPurchase() {
    await delay(1500);
    return { status: 'demo_completed', id: demoId(), charged: false, delivered: false };
  },

  async startSale() {
    await delay(1500);
    return { status: 'demo_completed', id: demoId(), charged: false, delivered: false };
  },
};

function quoteUnits(assetId: AssetId, amount: number): bigint {
  const decimals = getAsset(assetId)!.decimals;
  return toBaseUnits(amount.toFixed(Math.min(decimals, 8)), decimals);
}

function ownAddress(assetId: AssetId): string {
  const addresses = useWallet.getState().addresses;
  if (!addresses) throw new Error('NO_WALLET');
  return addressFor(assetId, addresses);
}

function notify(kind: 'buy' | 'sell', assetId: AssetId, units: bigint, hash: string) {
  const notes = useNotifications.getState();
  if (notes.enabled) notes.add({ id: `${kind}:${hash}`, kind, assetId, raw: units.toString() });
}

export const ledgerDemoRamp: RampProvider = {
  ...demoRamp,
  id: 'demo-ledger',

  async startPurchase(quote, method) {
    const res = await demoRamp.startPurchase(quote, method);
    const units = quoteUnits(quote.assetId, quote.cryptoAmount);
    const hash = await ledgerRamp('buy', quote.assetId, ownAddress(quote.assetId), units);
    notify('buy', quote.assetId, units, hash);
    return { ...res, delivered: true };
  },

  async startSale(quote, payout) {
    const units = quoteUnits(quote.assetId, quote.cryptoAmount);
    const address = ownAddress(quote.assetId);
    const res = await demoRamp.startSale(quote, payout);
    const hash = await ledgerRamp('sell', quote.assetId, address, units);
    notify('sell', quote.assetId, units, hash);
    return { ...res, delivered: true };
  },
};

export const getRampProvider = (): RampProvider | null => (isDemo() ? ledgerDemoRamp : null);
