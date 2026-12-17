import { fromBaseUnits, maxSendable, sanitizeAmountInput, toBaseUnits } from '@/core/amount';

describe('amounts', () => {
  test('round trip', () => {
    expect(toBaseUnits('1.5', 18)).toBe(1500000000000000000n);
    expect(toBaseUnits('0,000001', 6)).toBe(1n);
    expect(fromBaseUnits(1500000n, 6)).toBe('1.5');
    expect(fromBaseUnits(0n, 6)).toBe('0');
  });
  test('rejects bad input', () => {
    expect(() => toBaseUnits('1.0000001', 6)).toThrow();
    expect(() => toBaseUnits('abc', 6)).toThrow();
  });
  test('max for native coin subtracts fee', () => {
    expect(maxSendable(1_000_000n, 268_000n, true)).toBe(732_000n);
    expect(maxSendable(100n, 268_000n, true)).toBe(0n);
  });
  test('max for token keeps full balance', () => expect(maxSendable(5_000_000n, 268_000n, false)).toBe(5_000_000n));
  test('sanitizes typing', () => {
    expect(sanitizeAmountInput('01,234567', 4)).toBe('1.2345');
    expect(sanitizeAmountInput('1.2.3', 6)).toBe('1.23');
  });
});
