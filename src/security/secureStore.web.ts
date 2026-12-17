import { deviceKey } from '@/demo/device';

const PREFIX = 'monvex.web.';
const LEGACY_PREFIX = 'qalqan.web.';

function store(): Storage | null {
  try {
    return globalThis.localStorage ?? null;
  } catch {
    return null;
  }
}

const memory = new Map<string, string>();

export async function secureGet(key: string): Promise<string | null> {
  const s = store();
  if (!s) return memory.get(key) ?? null;
  const current = s.getItem(PREFIX + deviceKey(key));
  if (current !== null) return current;
  const legacy = s.getItem(LEGACY_PREFIX + deviceKey(key));
  if (legacy === null) return null;
  s.setItem(PREFIX + deviceKey(key), legacy);
  if (s.getItem(PREFIX + deviceKey(key)) === legacy) s.removeItem(LEGACY_PREFIX + deviceKey(key));
  return legacy;
}

export async function secureSet(key: string, value: string): Promise<void> {
  const s = store();
  if (s) s.setItem(PREFIX + deviceKey(key), value);
  else memory.set(key, value);
}

export async function secureDelete(key: string): Promise<void> {
  const s = store();
  if (s) {
    s.removeItem(PREFIX + deviceKey(key));
    s.removeItem(LEGACY_PREFIX + deviceKey(key));
  }
  else memory.delete(key);
}
