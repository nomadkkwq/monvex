import { RampQuoteError, demoRamp, formatCardInput, luhnValid, type BuyQuote, type SellQuote } from '@/services/demoRamp';
import type { PriceData } from '@/services/prices';

const prices: PriceData = {
  rates: {
    ethereum: { usd: 3000, eur: 2700, aed: 11010, kzt: 1500000 },
    tron: { usd: 0.25, eur: 0.22, aed: 0.92, kzt: 125 },
    tether: { usd: 1, eur: 0.9, aed: 3.67, kzt: 500 },
    bitcoin: { usd: 60000, eur: 54000, aed: 220000, kzt: 30000000 },
  },
  change24h: { ethereum: 0, tron: 0, tether: 0, bitcoin: 0 },
  updatedAt: Date.now(),
};

describe('demo ramp', () => {
  test('luhn', () => {
    expect(luhnValid('4242 4242 4242 4242')).toBe(true);
    expect(luhnValid('4242 4242 4242 4241')).toBe(false);
    expect(luhnValid('1234')).toBe(false);
    expect(formatCardInput('4242424242424242')).toBe('4242 4242 4242 4242');
  });

  test('buy quote: 2.5% provider fee plus network fee', async () => {
    const q = (await demoRamp.getQuote({ kind: 'buy', assetId: 'usdt-nile', fiat: 'USD', fiatAmount: 100 }, prices)) as BuyQuote;
    expect(q.providerFee).toBe(2.5);
    expect(q.networkFee).toBe(1);
    expect(q.cryptoAmount).toBeCloseTo(96.5, 6);
    expect(q.expiresAt).toBeGreaterThan(Date.now());
  });

  test('limits are converted from USD', async () => {
    expect(demoRamp.limits('KZT', prices)).toEqual({ min: 10000, max: 1000000 });
    await expect(demoRamp.getQuote({ kind: 'buy', assetId: 'usdt-nile', fiat: 'KZT', fiatAmount: 5000 }, prices)).rejects.toEqual(new RampQuoteError('BELOW_MIN'));
    await expect(demoRamp.getQuote({ kind: 'buy', assetId: 'usdt-nile', fiat: 'USD', fiatAmount: 5000 }, prices)).rejects.toEqual(new RampQuoteError('ABOVE_MAX'));
  });

  test('sell quote', async () => {
    const q = (await demoRamp.getQuote({ kind: 'sell', assetId: 'usdt-nile', fiat: 'KZT', cryptoAmount: 100 }, prices)) as SellQuote;
    expect(q.fiatAmount).toBe(50000 - 1250 - 500);
  });

  test('demo purchase never charges or delivers', async () => {
    const q = (await demoRamp.getQuote({ kind: 'buy', assetId: 'eth-sepolia', fiat: 'EUR', fiatAmount: 100 }, prices)) as BuyQuote;
    const r = await demoRamp.startPurchase(q, 'card');
    expect(r).toMatchObject({ status: 'demo_completed', charged: false, delivered: false });
    expect(r.id).toMatch(/^DEMO-/);
  });
});
