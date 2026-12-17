import i18n from 'i18next';
import { initReactI18next } from 'react-i18next';
import { DevSettings, I18nManager, Platform } from 'react-native';
import * as Updates from 'expo-updates';
import { kv } from '@/store/storage';
import type { Language } from '@/store/settings';
import ru from './ru.json';
import en from './en.json';
import zh from './zh.json';
import ar from './ar.json';

export const resources = { ru: { translation: ru }, en: { translation: en }, zh: { translation: zh }, ar: { translation: ar } };

export function initI18n(language: Language) {
  if (i18n.isInitialized) {
    if (i18n.language !== language) i18n.changeLanguage(language);
    return i18n;
  }
  i18n.use(initReactI18next).init({
    resources,
    lng: language,
    fallbackLng: 'en',
    interpolation: { escapeValue: false },
    returnNull: false,
  });
  return i18n;
}

export { INTL_LOCALE } from './locales';

export const isRtlLanguage = (language: Language) => language === 'ar';

export function needsRtlRestart(language: Language) {
  if (Platform.OS === 'web') return false;
  return !!I18nManager.isRTL !== isRtlLanguage(language);
}

export function applyRtl(language: Language) {
  const rtl = isRtlLanguage(language);
  if (Platform.OS === 'web') {
    const root = globalThis.document?.documentElement;
    if (root) {
      root.dir = rtl ? 'rtl' : 'ltr';
      root.lang = language;
    }
    return;
  }
  I18nManager.allowRTL(rtl);
  I18nManager.forceRTL(rtl);
}

export async function reloadApp() {
  if (Platform.OS === 'web') {
    globalThis.location?.reload();
    return;
  }
  if (!__DEV__) {
    try {
      await Updates.reloadAsync();
      return;
    } catch {}
  }
  DevSettings.reload();
}

export default i18n;

const RTL_RELOAD_KEY = 'rtl.reloadAttempt';

export async function syncRtlOnStartup(language: Language) {
  if (Platform.OS === 'web') {
    applyRtl(language);
    return;
  }
  if (!needsRtlRestart(language)) return;
  const last = Number((await kv.getItem(RTL_RELOAD_KEY)) ?? 0);
  if (Date.now() - last < 15_000) return;
  await kv.setItem(RTL_RELOAD_KEY, String(Date.now()));
  applyRtl(language);
  await reloadApp();
}
