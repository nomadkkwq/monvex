import { Platform } from 'react-native';

const NAME_PREFIX = 'qalqan-device:';
const VALID = /^[a-z0-9_-]{1,16}$/;

function detect(): string | null {
  if (Platform.OS !== 'web') return null;
  try {
    const win = globalThis as unknown as { name?: string };
    const fromName = typeof win.name === 'string' && win.name.startsWith(NAME_PREFIX) ? win.name.slice(NAME_PREFIX.length) : null;
    const fromQuery = new URLSearchParams(globalThis.location?.search ?? '').get('device');
    const id = (fromQuery ?? fromName ?? '').toLowerCase();
    if (!VALID.test(id)) return null;
    win.name = NAME_PREFIX + id;
    return id;
  } catch {
    return null;
  }
}

export const DEMO_DEVICE = detect();
export const DEMO_LEDGER = DEMO_DEVICE !== null;

export const deviceKey = (key: string) => (DEMO_DEVICE ? `dev.${DEMO_DEVICE}.${key}` : key);
