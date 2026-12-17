import { formatCrypto, formatFiat, fiatValue, usdTo } from '@/services/fx';
import { INTL_LOCALE } from '@/i18n/locales';
import type { PriceData } from '@/services/prices';

const norm = (s: string) => s.replace(/[  ]/g, ' ');

describe('fiat formatting in 4 currencies', () => {
  test('ru', () => {
    expect(norm(formatFiat(1234.56, 'KZT', INTL_LOCALE.ru))).toBe('1 234,56 ₸');
    expect(norm(formatFiat(1234.56, 'USD', INTL_LOCALE.ru))).toBe('1 234,56 $');
    expect(norm(formatFiat(1234.56, 'EUR', INTL_LOCALE.ru))).toBe('1 234,56 €');
  });
  test('en', () => {
    expect(norm(formatFiat(1234.56, 'USD', INTL_LOCALE.en))).toBe('$1,234.56');
    expect(norm(formatFiat(1234.56, 'AED', INTL_LOCALE.en))).toBe('AED 1,234.56');
  });
  test('arabic uses western digits', () => {
    const s = formatFiat(1234.56, 'AED', INTL_LOCALE.ar);
    expect(s).toMatch(/1,234\.56/);
    expect(s).not.toMatch(/[٠-٩]/);
  });
  test('zh', () => expect(norm(formatFiat(1234.56, 'EUR', INTL_LOCALE.zh))).toBe('€1,234.56'));
});

describe('crypto formatting and conversion', () => {
  test('crypto amounts', () => {
    expect(norm(formatCrypto(1234567890n, 'usdt-nile', INTL_LOCALE.ru))).toBe('1 234,56789 USDT');
    expect(formatCrypto(1500000000000000000n, 'eth-sepolia', INTL_LOCALE.en)).toBe('1.5 ETH');
  });
  const prices: PriceData = {
    rates: {
      ethereum: { usd: 3000, eur: 2700, aed: 11010, kzt: 1500000 },
      tron: { usd: 0.25, eur: 0.22, aed: 0.92, kzt: 125 },
      tether: { usd: 1, eur: 0.9, aed: 3.67, kzt: 500 },
      bitcoin: { usd: 60000, eur: 54000, aed: 220000, kzt: 30000000 },
    },
    change24h: { ethereum: 1, tron: 0, tether: 0, bitcoin: -1 },
    updatedAt: 0,
  };
  test('value in fiat', () => {
    expect(fiatValue('usdt-nile', 10_000_000n, prices, 'KZT')).toBe(5000);
    expect(fiatValue('eth-sepolia', 500000000000000000n, prices, 'USD')).toBe(1500);
  });
  test('usd to other currency via USDT rate', () => {
    expect(usdTo('KZT', prices)).toBe(500);
    expect(usdTo('USD', prices)).toBe(1);
  });
});
