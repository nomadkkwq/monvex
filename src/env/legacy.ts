export const LEGACY_PREFIXES: [from: string, to: string][] = [
  ['qalqan.web.', 'monvex.web.'],
  ['qalqan.demoLedger.', 'monvex.demoLedger.'],
  ['qalqan.single', 'monvex.single'],
];

export const MIGRATION_MARK = 'monvex.migration.v1';

type KeyStore = {
  readonly length: number;
  key(i: number): string | null;
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
  removeItem(k: string): void;
};

export function migrateLegacyKeys(store: KeyStore): { moved: number; kept: number } {
  let moved = 0;
  let kept = 0;
  const keys: string[] = [];
  for (let i = 0; i < store.length; i++) {
    const k = store.key(i);
    if (k) keys.push(k);
  }
  for (const key of keys) {
    const rule = LEGACY_PREFIXES.find(([from]) => key.startsWith(from));
    if (!rule) continue;
    const target = rule[1] + key.slice(rule[0].length);
    const value = store.getItem(key);
    if (value === null) continue;
    const existing = store.getItem(target);
    if (existing === null) store.setItem(target, value);
    if (store.getItem(target) === value) {
      store.removeItem(key);
      moved++;
    } else {
      kept++;
    }
  }
  store.setItem(MIGRATION_MARK, String(Date.now()));
  return { moved, kept };
}

export function migrateLegacyWebStorage() {
  try {
    const s = globalThis.localStorage;
    if (s) migrateLegacyKeys(s);
  } catch {}
  try {
    const ss = globalThis.sessionStorage;
    if (ss) migrateLegacyKeys(ss);
  } catch {}
}
