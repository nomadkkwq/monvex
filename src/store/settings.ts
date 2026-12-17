import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { getLocales } from 'expo-localization';
import { SECURITY, type Fiat } from '@/config';
import { persistStorage } from './storage';

export type Language = 'ru' | 'en' | 'zh' | 'ar';
export type ThemeMode = 'dark' | 'light' | 'system';

export const LANGUAGES: Language[] = ['ru', 'en', 'zh', 'ar'];

export function detectLanguage(): Language {
  try {
    const code = getLocales()[0]?.languageCode ?? 'en';
    return (LANGUAGES as string[]).includes(code) ? (code as Language) : 'en';
  } catch {
    return 'en';
  }
}

type SettingsState = {
  language: Language;
  currency: Fiat;
  theme: ThemeMode;
  autoLockSec: number;
  hideBalances: boolean;
  hideOnStart: boolean;
  showHiddenTx: boolean;
  setLanguage: (language: Language) => void;
  setCurrency: (currency: Fiat) => void;
  setTheme: (theme: ThemeMode) => void;
  setAutoLockSec: (sec: number) => void;
  toggleHideBalances: () => void;
  setHideOnStart: (v: boolean) => void;
  setShowHiddenTx: (value: boolean) => void;
  reset: () => void;
};

const defaults = () => ({
  language: detectLanguage(),
  currency: 'USD' as Fiat,
  theme: 'dark' as ThemeMode,
  autoLockSec: SECURITY.defaultAutoLockSec,
  hideBalances: false,
  hideOnStart: false,
  showHiddenTx: false,
});

export const useSettings = create<SettingsState>()(
  persist(
    (set, get) => ({
      ...defaults(),
      setLanguage: (language) => set({ language }),
      setCurrency: (currency) => set({ currency }),
      setTheme: (theme) => set({ theme }),
      setAutoLockSec: (autoLockSec) => set({ autoLockSec }),
      toggleHideBalances: () => set((s) => ({ hideBalances: !s.hideBalances })),
      setHideOnStart: (hideOnStart) => set({ hideOnStart }),
      setShowHiddenTx: (showHiddenTx) => set({ showHiddenTx }),
      reset: () => set({ ...defaults(), language: get().language }),
    }),
    {
      name: 'settings.v1',
      storage: persistStorage,
      partialize: ({ language, currency, theme, autoLockSec, hideBalances, hideOnStart, showHiddenTx }) => ({
        language,
        currency,
        theme,
        autoLockSec,
        hideBalances,
        hideOnStart,
        showHiddenTx,
      }),
    },
  ),
);
