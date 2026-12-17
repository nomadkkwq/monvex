export class AmountError extends Error {}

export function toBaseUnits(input: string, decimals: number): bigint {
  const s = input.trim().replace(',', '.');
  if (!/^\d*\.?\d*$/.test(s) || s === '' || s === '.') throw new AmountError('format');
  const [int, frac = ''] = s.split('.');
  if (frac.length > decimals) throw new AmountError('decimals');
  return BigInt((int || '0') + frac.padEnd(decimals, '0'));
}

export function fromBaseUnits(value: bigint, decimals: number, maxFraction = decimals): string {
  const neg = value < 0n;
  const v = neg ? -value : value;
  const base = 10n ** BigInt(decimals);
  const int = v / base;
  let frac = (v % base).toString().padStart(decimals, '0').slice(0, maxFraction).replace(/0+$/, '');
  const out = frac ? `${int}.${frac}` : int.toString();
  return neg ? `-${out}` : out;
}

export const toNumber = (value: bigint, decimals: number) => Number(fromBaseUnits(value, decimals));

export function maxSendable(balance: bigint, fee: bigint, native: boolean): bigint {
  if (!native) return balance;
  const rest = balance - fee;
  return rest > 0n ? rest : 0n;
}

export function sanitizeAmountInput(text: string, decimals: number): string {
  let s = text.replace(',', '.').replace(/[^\d.]/g, '');
  const dot = s.indexOf('.');
  if (dot >= 0) s = s.slice(0, dot + 1) + s.slice(dot + 1).replace(/\./g, '').slice(0, decimals);
  if (/^0\d/.test(s)) s = s.replace(/^0+(?=\d)/, '');
  return s;
}
