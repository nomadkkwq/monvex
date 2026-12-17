import { Platform } from 'react-native';

export const DEVICE_NAME_PREFIX = 'monvex-device:';
export const LEGACY_DEVICE_NAME_PREFIX = 'qalqan-device:';
const VALID = /^[a-z0-9_-]{1,16}$/;

export function parseDeviceName(name: unknown): string | null {
  if (typeof name !== 'string') return null;
  for (const prefix of [DEVICE_NAME_PREFIX, LEGACY_DEVICE_NAME_PREFIX]) {
    if (name.startsWith(prefix)) {
      const id = name.slice(prefix.length).toLowerCase();
      return VALID.test(id) ? id : null;
    }
  }
  return null;
}

function detect(): string | null {
  if (Platform.OS !== 'web') return null;
  try {
    const win = globalThis as unknown as { name?: string };
    const fromQuery = new URLSearchParams(globalThis.location?.search ?? '').get('device');
    const id = (fromQuery ?? parseDeviceName(win.name) ?? '').toLowerCase();
    if (!VALID.test(id)) return null;
    win.name = DEVICE_NAME_PREFIX + id;
    return id;
  } catch {
    return null;
  }
}

export const DEMO_DEVICE = detect();
export const IS_DEVICE_SIMULATOR = DEMO_DEVICE !== null;

export const deviceKey = (key: string) => (DEMO_DEVICE ? `dev.${DEMO_DEVICE}.${key}` : key);
