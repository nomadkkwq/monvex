import AsyncStorage from '@react-native-async-storage/async-storage';
import { create } from 'zustand';
import { IS_DEVICE_SIMULATOR, deviceKey } from '@/demo/device';
import { ENVIRONMENTS, isProductionReady } from './environments';

export type AppMode = 'DEMO' | 'TESTNET' | 'PRODUCTION';
export const APP_MODES: AppMode[] = ['DEMO', 'TESTNET', 'PRODUCTION'];
export const MODE_STORAGE_KEY = 'app.mode.v1';

export const parseMode = (v: unknown): AppMode | null => (typeof v === 'string' && (APP_MODES as string[]).includes(v.toUpperCase()) ? (v.toUpperCase() as AppMode) : null);

export function resolveMode(requested: AppMode | null, fallback: AppMode): AppMode {
  const mode = requested ?? fallback;
  if (mode === 'PRODUCTION' && !isProductionReady()) return fallback === 'PRODUCTION' ? 'TESTNET' : fallback;
  return mode;
}

export function defaultMode(): AppMode {
  const fromEnv = parseMode(process.env.EXPO_PUBLIC_APP_MODE);
  if (IS_DEVICE_SIMULATOR) return 'DEMO';
  return resolveMode(fromEnv, 'TESTNET');
}

function readSync(): AppMode | null {
  try {
    const s = globalThis.localStorage;
    return s ? parseMode(s.getItem(deviceKey(MODE_STORAGE_KEY))) : null;
  } catch {
    return null;
  }
}

type ModeState = {
  mode: AppMode;
  hydrated: boolean;
  setMode: (mode: AppMode) => Promise<{ ok: true } | { ok: false; reason: 'PRODUCTION_BLOCKED' }>;
  hydrate: () => Promise<void>;
};

const initial = readSync();

export const useAppMode = create<ModeState>((set, get) => ({
  mode: resolveMode(initial, defaultMode()),
  hydrated: initial !== null || typeof globalThis.localStorage !== 'undefined',
  setMode: async (mode) => {
    if (mode === 'PRODUCTION' && !isProductionReady()) return { ok: false, reason: 'PRODUCTION_BLOCKED' };
    await AsyncStorage.setItem(deviceKey(MODE_STORAGE_KEY), mode).catch(() => {});
    set({ mode });
    return { ok: true };
  },
  hydrate: async () => {
    if (get().hydrated) return;
    const stored = parseMode(await AsyncStorage.getItem(deviceKey(MODE_STORAGE_KEY)).catch(() => null));
    set({ mode: resolveMode(stored, defaultMode()), hydrated: true });
  },
}));

export const getMode = () => useAppMode.getState().mode;
export const isDemo = () => getMode() === 'DEMO';
export const useIsDemo = () => useAppMode((s) => s.mode === 'DEMO');
export const currentEnvironment = () => ENVIRONMENTS[getMode()];
