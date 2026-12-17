import { ledgerBalance, ledgerHistory, ledgerRamp, ledgerSwap, resetLedger, useMemoryBackendForTests, SWAP_COUNTERPARTY } from '@/demo/ledger';
import { demoPrices } from '@/services/prices';
import { quoteSwap } from '@/services/swap';

const TRON = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const ETH = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';

beforeEach(() => {
  useMemoryBackendForTests();
  resetLedger();
});

describe('swap', () => {
  it('quotes by USD prices minus a 0.5% fee', () => {
    const q = quoteSwap('usdt-nile', 'eth-sepolia', 3000_000000n, demoPrices());
    if (typeof q === 'string') throw new Error(q);
    expect(q.fee).toBe(15_000000n);
    expect(q.receive).toBe(995_000_000_000_000_000n);
  });

  it('rejects the same asset, zero amount and missing prices', () => {
    expect(quoteSwap('usdt-nile', 'usdt-nile', 1n, demoPrices())).toBe('SAME_ASSET');
    expect(quoteSwap('usdt-nile', 'eth-sepolia', 0n, demoPrices())).toBe('BAD_AMOUNT');
    expect(quoteSwap('usdt-nile', 'eth-sepolia', 1_000000n, null)).toBe('NO_PRICE');
  });

  it('moves balances between assets in the ledger and records both legs', async () => {
    await ledgerRamp('buy', 'usdt-nile', TRON, 100_000000n);
    await ledgerSwap({ assetId: 'usdt-nile', address: TRON, amount: 40_000000n }, { assetId: 'eth-sepolia', address: ETH, amount: 10n ** 16n });
    expect(await ledgerBalance('usdt-nile', TRON)).toBe(60_000000n);
    expect(await ledgerBalance('eth-sepolia', ETH)).toBe(10n ** 16n);
    expect((await ledgerHistory('eth-sepolia', ETH))[0]).toMatchObject({ direction: 'in', counterparty: SWAP_COUNTERPARTY });
    expect((await ledgerHistory('usdt-nile', TRON))[0]).toMatchObject({ direction: 'out', counterparty: SWAP_COUNTERPARTY });
  });

  it('refuses to swap more than the balance', async () => {
    await ledgerRamp('buy', 'usdt-nile', TRON, 10_000000n);
    await expect(ledgerSwap({ assetId: 'usdt-nile', address: TRON, amount: 11_000000n }, { assetId: 'trx-nile', address: TRON, amount: 1n })).rejects.toMatchObject({ code: 'INSUFFICIENT_FUNDS' });
    expect(await ledgerBalance('trx-nile', TRON)).toBe(0n);
  });
});
