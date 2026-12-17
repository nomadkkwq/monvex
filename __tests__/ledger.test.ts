import { DEMO_FEES, RAMP_COUNTERPARTY, ledgerBalance, ledgerEstimateFee, ledgerHistory, ledgerRamp, ledgerSend, ledgerTxStatus, resetLedger, useMemoryBackendForTests } from '@/demo/ledger';

const ALICE_ETH = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const BOB_ETH = '0x1111111111111111111111111111111111111111';
const ALICE_TRON = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';
const BOB_TRON = 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf';
const ETH = 10n ** 18n;
const TRX = 10n ** 6n;

beforeEach(() => {
  useMemoryBackendForTests();
  resetLedger();
});

describe('demo ledger', () => {
  it('credits a purchase and records it in history', async () => {
    await ledgerRamp('buy', 'eth-sepolia', ALICE_ETH, ETH);
    expect(await ledgerBalance('eth-sepolia', ALICE_ETH)).toBe(ETH);
    expect(await ledgerBalance('eth-sepolia', ALICE_ETH.toLowerCase())).toBe(ETH);
    const [tx] = await ledgerHistory('eth-sepolia', ALICE_ETH);
    expect(tx).toMatchObject({ direction: 'in', raw: ETH.toString(), counterparty: RAMP_COUNTERPARTY });
  });

  it('moves ETH between wallets and charges the fee to the sender', async () => {
    await ledgerRamp('buy', 'eth-sepolia', ALICE_ETH, ETH);
    const fee = await ledgerEstimateFee('eth-sepolia', BOB_ETH);
    const amount = ETH / 4n;
    const hash = await ledgerSend('eth-sepolia', ALICE_ETH, BOB_ETH, amount, fee);
    expect(hash).toMatch(/^0x[0-9a-f]{64}$/);
    expect(await ledgerBalance('eth-sepolia', ALICE_ETH)).toBe(ETH - amount - fee.fee);
    expect(await ledgerBalance('eth-sepolia', BOB_ETH)).toBe(amount);
    expect((await ledgerHistory('eth-sepolia', BOB_ETH))[0]).toMatchObject({ direction: 'in', counterparty: ALICE_ETH, hash });
    expect((await ledgerHistory('eth-sepolia', ALICE_ETH))[0]).toMatchObject({ direction: 'out', counterparty: BOB_ETH, fee: fee.fee.toString() });
    expect(await ledgerTxStatus(hash)).toBe('pending');
  });

  it('rejects a transfer above the balance without changing anything', async () => {
    await ledgerRamp('buy', 'eth-sepolia', ALICE_ETH, ETH);
    const fee = await ledgerEstimateFee('eth-sepolia', BOB_ETH);
    await expect(ledgerSend('eth-sepolia', ALICE_ETH, BOB_ETH, ETH, fee)).rejects.toMatchObject({ code: 'INSUFFICIENT_FUNDS' });
    expect(await ledgerBalance('eth-sepolia', ALICE_ETH)).toBe(ETH);
    expect(await ledgerBalance('eth-sepolia', BOB_ETH)).toBe(0n);
  });

  it('pays USDT fees in USDT without needing TRX', async () => {
    await ledgerRamp('buy', 'usdt-nile', ALICE_TRON, 100n * TRX);
    const fee = await ledgerEstimateFee('usdt-nile', BOB_TRON);
    expect(fee).toMatchObject({ feeAssetId: 'usdt-nile', fee: DEMO_FEES.usdtNewHolder });
    await ledgerSend('usdt-nile', ALICE_TRON, BOB_TRON, 10n * TRX, fee);
    expect(await ledgerBalance('usdt-nile', BOB_TRON)).toBe(10n * TRX);
    expect(await ledgerBalance('usdt-nile', ALICE_TRON)).toBe(90n * TRX - fee.fee);
    expect(await ledgerBalance('trx-nile', ALICE_TRON)).toBe(0n);
    expect((await ledgerEstimateFee('usdt-nile', BOB_TRON)).fee).toBe(DEMO_FEES.usdtTransfer);
  });

  it('rejects a USDT transfer when amount plus fee exceeds the balance', async () => {
    await ledgerRamp('buy', 'usdt-nile', ALICE_TRON, 10n * TRX);
    const fee = await ledgerEstimateFee('usdt-nile', BOB_TRON);
    await expect(ledgerSend('usdt-nile', ALICE_TRON, BOB_TRON, 10n * TRX, fee)).rejects.toMatchObject({ code: 'INSUFFICIENT_FUNDS' });
    expect(await ledgerBalance('usdt-nile', ALICE_TRON)).toBe(10n * TRX);
  });

  it('charges TRON activation only for a new recipient', async () => {
    expect((await ledgerEstimateFee('trx-nile', BOB_TRON)).tron?.activation).toBe(true);
    await ledgerRamp('buy', 'trx-nile', BOB_TRON, TRX);
    expect((await ledgerEstimateFee('trx-nile', BOB_TRON)).fee).toBe(DEMO_FEES.trxTransfer);
  });

  it('debits a sale and refuses to sell more than the balance', async () => {
    await ledgerRamp('buy', 'trx-nile', ALICE_TRON, 10n * TRX);
    await ledgerRamp('sell', 'trx-nile', ALICE_TRON, 4n * TRX);
    expect(await ledgerBalance('trx-nile', ALICE_TRON)).toBe(6n * TRX);
    await expect(ledgerRamp('sell', 'trx-nile', ALICE_TRON, 7n * TRX)).rejects.toMatchObject({ code: 'INSUFFICIENT_FUNDS' });
  });

  it('renames demo counterparties stored before the rebrand', async () => {
    const raw = JSON.stringify({ v: 1, balances: { [`usdt-nile:${ALICE_TRON}`]: '5000000' }, txs: [{ hash: 'h1', assetId: 'usdt-nile', kind: 'buy', from: 'Qalqan Pay · DEMO', to: ALICE_TRON, raw: '5000000', fee: '0', feeAssetId: 'usdt-nile', timestamp: 1 }] });
    useMemoryBackendForTests(raw);
    const txs = await ledgerHistory('usdt-nile', ALICE_TRON);
    expect(txs[0].counterparty).toBe(RAMP_COUNTERPARTY);
  });
});
