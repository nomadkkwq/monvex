import { Alert } from 'react-native';
import { useTranslation } from 'react-i18next';
import { applyRtl, needsRtlRestart, reloadApp } from '@/i18n';
import { useSettings, type Language } from '@/store/settings';

export const LANGUAGE_NAMES: Record<Language, string> = { ru: 'Русский', en: 'English', zh: '中文', ar: 'العربية' };

export function useChangeLanguage() {
  const { t } = useTranslation();
  const setLanguage = useSettings((s) => s.setLanguage);
  return (language: Language) => {
    if (!needsRtlRestart(language)) {
      setLanguage(language);
      applyRtl(language);
      return;
    }
    Alert.alert(t('settings.restartTitle'), t('settings.restartText'), [
      { text: t('common.cancel'), style: 'cancel' },
      {
        text: t('settings.restartOk'),
        onPress: () => {
          setLanguage(language);
          applyRtl(language);
          setTimeout(() => reloadApp().catch(() => {}), 500);
        },
      },
    ]);
  };
}
