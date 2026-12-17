import { buildPaymentLink, parsePayment } from '@/core/payment';

const ETH = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
const TRON = 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH';

describe('payment links', () => {
  it('round-trips our own link with an amount', () => {
    const link = buildPaymentLink('usdt-nile', TRON, '25');
    expect(parsePayment(link)).toEqual({ chain: 'tron', assetId: 'usdt-nile', to: TRON, amount: '25' });
  });

  it('builds monvex links and still reads links made before the rebrand', () => {
    expect(buildPaymentLink('usdt-nile', TRON, '25').startsWith('monvex:pay?')).toBe(true);
    expect(parsePayment(`qalqan:pay?asset=usdt-nile&to=${TRON}&amount=7`)).toEqual({ chain: 'tron', assetId: 'usdt-nile', to: TRON, amount: '7' });
  });

  it('rejects an address from another network', () => {
    expect(parsePayment(buildPaymentLink('usdt-nile', ETH, '5'))).toBeNull();
  });

  it('reads EIP-681 value in wei', () => {
    expect(parsePayment(`ethereum:${ETH}@11155111?value=1500000000000000000`)).toMatchObject({ assetId: 'eth-sepolia', to: ETH, amount: '1.5' });
  });

  it('reads tron: URIs and plain addresses', () => {
    expect(parsePayment(`tron:${TRON}?amount=3`)).toMatchObject({ chain: 'tron', to: TRON, amount: '3' });
    expect(parsePayment(ETH.toLowerCase())).toMatchObject({ chain: 'eth', to: ETH });
    expect(parsePayment(TRON)).toEqual({ chain: 'tron', to: TRON });
  });

  it('ignores junk and bad amounts', () => {
    expect(parsePayment('hello')).toBeNull();
    expect(parsePayment(`tron:${TRON}?amount=-1`)).toEqual({ chain: 'tron', assetId: 'trx-nile', to: TRON, amount: undefined });
  });
});
