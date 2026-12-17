import { checkAddress, checkBtcTestnetAddress, checkEthAddress, checkTronAddress, findLookalike, isLookalike } from '@/core/validate';

describe('ethereum addresses', () => {
  test('valid checksummed', () => expect(checkEthAddress('0x9858EfFD232B4033E47d90003D41EC34EcaEda94')).toEqual({ ok: true, address: '0x9858EfFD232B4033E47d90003D41EC34EcaEda94' }));
  test('valid lowercase is normalized to checksum', () =>
    expect(checkEthAddress('0x9858effd232b4033e47d90003d41ec34ecaeda94')).toEqual({ ok: true, address: '0x9858EfFD232B4033E47d90003D41EC34EcaEda94' }));
  test('bad checksum', () => expect(checkEthAddress('0x9858EfFD232B4033E47d90003D41EC34EcaEdA94')).toEqual({ ok: false, error: 'checksum' }));
  test('bad format', () => {
    expect(checkEthAddress('0x123')).toEqual({ ok: false, error: 'format' });
    expect(checkEthAddress('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH')).toEqual({ ok: false, error: 'format' });
  });
  test('empty', () => expect(checkEthAddress('  ')).toEqual({ ok: false, error: 'empty' }));
});

describe('tron addresses', () => {
  test('valid', () => expect(checkTronAddress('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH').ok).toBe(true));
  test('usdt contract is a valid address', () => expect(checkTronAddress('TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf').ok).toBe(true));
  test('one changed char breaks checksum', () => expect(checkTronAddress('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdJ')).toEqual({ ok: false, error: 'checksum' }));
  test('ethereum address in tron field', () => expect(checkTronAddress('0x9858EfFD232B4033E47d90003D41EC34EcaEda94')).toEqual({ ok: false, error: 'network' }));
  test('garbage', () => expect(checkTronAddress('T123')).toEqual({ ok: false, error: 'format' }));
});

describe('bitcoin testnet addresses', () => {
  test('valid', () => expect(checkBtcTestnetAddress('tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl').ok).toBe(true));
  test('mainnet rejected', () => expect(checkBtcTestnetAddress('bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu')).toEqual({ ok: false, error: 'network' }));
  test('bad checksum', () => expect(checkBtcTestnetAddress('tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkm')).toEqual({ ok: false, error: 'checksum' }));
});

describe('dispatcher', () => {
  test('routes by chain', () => {
    expect(checkAddress('eth', '0x9858EfFD232B4033E47d90003D41EC34EcaEda94').ok).toBe(true);
    expect(checkAddress('tron', 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH').ok).toBe(true);
    expect(checkAddress('btc', 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl').ok).toBe(true);
  });
});

describe('address poisoning', () => {
  const known = '0x9858EfFD232B4033E47d90003D41EC34EcaEda94';
  test('same first 4 and last 4 but different', () => expect(isLookalike('eth', '0x9858000000000000000000000000000000Eda94', known)).toBe(true));
  test('identical is not a lookalike', () => expect(isLookalike('eth', known.toLowerCase(), known)).toBe(false));
  test('unrelated', () => expect(isLookalike('eth', '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed', known)).toBe(false));
  test('tron lookalike', () => expect(findLookalike('tron', 'TUEZS'+'a'.repeat(25)+'WYdH', ['TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH'])).toBe('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH'));
});
