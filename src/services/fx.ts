import { getAsset, type AssetId, type Fiat } from '@/config';
import { fromBaseUnits } from '@/core/amount';
import type { PriceData } from './prices';

export function priceOf(assetId: AssetId, prices: PriceData | null | undefined, currency: Fiat): number | null {
  const asset = getAsset(assetId);
  if (!asset || !prices) return null;
  const v = prices.rates[asset.coingeckoId]?.[currency.toLowerCase()];
  return typeof v === 'number' ? v : null;
}

export function fiatValue(assetId: AssetId, raw: bigint, prices: PriceData | null | undefined, currency: Fiat): number | null {
  const price = priceOf(assetId, prices, currency);
  const asset = getAsset(assetId);
  if (price === null || !asset) return null;
  return Number(fromBaseUnits(raw, asset.decimals)) * price;
}

export function usdTo(currency: Fiat, prices: PriceData | null | undefined): number | null {
  if (currency === 'USD') return 1;
  const t = prices?.rates.tether;
  if (!t?.usd || !t[currency.toLowerCase()]) return null;
  return t[currency.toLowerCase()] / t.usd;
}

export function formatFiat(value: number, currency: Fiat, locale: string): string {
  const options: Intl.NumberFormatOptions = {
    style: 'currency',
    currency,
    minimumFractionDigits: 2,
    maximumFractionDigits: Math.abs(value) >= 1 || value === 0 ? 2 : 4,
  };
  try {
    return new Intl.NumberFormat(locale, { ...options, currencyDisplay: 'narrowSymbol' }).format(value);
  } catch {
    return new Intl.NumberFormat(locale, options).format(value);
  }
}

export function formatNumber(value: number, locale: string, maxFraction = 6): string {
  return new Intl.NumberFormat(locale, { maximumFractionDigits: maxFraction }).format(value);
}

export function formatCrypto(raw: bigint, assetId: AssetId, locale: string, withSymbol = true): string {
  const asset = getAsset(assetId)!;
  const maxFraction = asset.decimals > 8 ? 6 : asset.decimals;
  const str = fromBaseUnits(raw, asset.decimals, maxFraction);
  const [int, frac] = str.replace('-', '').split('.');
  const intFormatted = new Intl.NumberFormat(locale, { maximumFractionDigits: 0, useGrouping: true }).format(Number(int));
  const decimal = new Intl.NumberFormat(locale).formatToParts(1.1).find((p) => p.type === 'decimal')?.value ?? '.';
  const n = (raw < 0n ? '-' : '') + intFormatted + (frac ? decimal + frac : '');
  return withSymbol ? `${n} ${asset.symbol}` : n;
}

export function formatPercent(value: number, locale: string): string {
  return new Intl.NumberFormat(locale, { style: 'percent', maximumFractionDigits: 2, signDisplay: 'exceptZero' }).format(value / 100);
}
