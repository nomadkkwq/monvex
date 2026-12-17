import { MIGRATION_MARK, migrateLegacyKeys } from '@/env/legacy';
import { parseDeviceName } from '@/demo/device';

function memoryStore(init: Record<string, string>) {
  const m = new Map(Object.entries(init));
  return {
    get length() {
      return m.size;
    },
    key: (i: number) => [...m.keys()][i] ?? null,
    getItem: (k: string) => m.get(k) ?? null,
    setItem: (k: string, v: string) => void m.set(k, v),
    removeItem: (k: string) => void m.delete(k),
    dump: () => Object.fromEntries(m),
  };
}

describe('legacy storage migration', () => {
  it('moves old wallet and ledger keys to the new prefix', () => {
    const s = memoryStore({ 'qalqan.web.dev.a.vault.mnemonic.v1': 'words', 'qalqan.demoLedger.v1': '{"v":1}', 'dev.a.settings.v1': '{}' });
    expect(migrateLegacyKeys(s)).toEqual({ moved: 2, kept: 0 });
    const d = s.dump();
    expect(d['monvex.web.dev.a.vault.mnemonic.v1']).toBe('words');
    expect(d['monvex.demoLedger.v1']).toBe('{"v":1}');
    expect(d['qalqan.web.dev.a.vault.mnemonic.v1']).toBeUndefined();
    expect(d['dev.a.settings.v1']).toBe('{}');
    expect(d[MIGRATION_MARK]).toBeDefined();
  });

  it('keeps the old key when the new one already holds different data', () => {
    const s = memoryStore({ 'qalqan.web.vault.mnemonic.v1': 'old', 'monvex.web.vault.mnemonic.v1': 'new' });
    expect(migrateLegacyKeys(s)).toEqual({ moved: 0, kept: 1 });
    expect(s.getItem('qalqan.web.vault.mnemonic.v1')).toBe('old');
    expect(s.getItem('monvex.web.vault.mnemonic.v1')).toBe('new');
  });

  it('accepts old and new simulator window names', () => {
    expect(parseDeviceName('monvex-device:a')).toBe('a');
    expect(parseDeviceName('qalqan-device:b')).toBe('b');
    expect(parseDeviceName('other:a')).toBeNull();
    expect(parseDeviceName('monvex-device:../x')).toBeNull();
  });
});
