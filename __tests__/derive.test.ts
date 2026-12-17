import { btcAddressFromKey, deriveAddresses, ethAddressFromKey, privateKeyAt, seedFromMnemonic, toChecksumAddress, tronAddressFromKey } from '@/core/derive';
import { PATHS } from '@/config';

const PUBLIC_TEST_PHRASE = 'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';

let seed: Uint8Array;
beforeAll(async () => {
  seed = await seedFromMnemonic(PUBLIC_TEST_PHRASE);
});

describe('derive', () => {
  test("ethereum m/44'/60'/0'/0/0", () => {
    expect(ethAddressFromKey(privateKeyAt(seed, PATHS.eth))).toBe('0x9858EfFD232B4033E47d90003D41EC34EcaEda94');
  });

  test("bitcoin mainnet BIP84 m/84'/0'/0'/0/0", () => {
    expect(btcAddressFromKey(privateKeyAt(seed, PATHS.btcMainnet), true)).toBe('bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu');
  });

  test("bitcoin testnet BIP84 m/84'/1'/0'/0/0", () => {
    expect(btcAddressFromKey(privateKeyAt(seed, PATHS.btc))).toBe('tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl');
  });

  test("tron m/44'/195'/0'/0/0", () => {
    expect(tronAddressFromKey(privateKeyAt(seed, PATHS.tron))).toBe('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH');
  });

  test('deriveAddresses returns all chains', () => {
    expect(deriveAddresses(seed)).toEqual({
      eth: '0x9858EfFD232B4033E47d90003D41EC34EcaEda94',
      tron: 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH',
      btc: 'tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl',
    });
  });

  test('EIP-55 checksum', () => {
    expect(toChecksumAddress('0x5aaeb6053f3e94c9b9a09f33669435e7ef1beaed')).toBe('0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed');
  });
});
