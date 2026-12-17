import { INTL_LOCALE } from '@/i18n';
import { useSettings } from '@/store/settings';

export function useLocale() {
  const language = useSettings((s) => s.language);
  return INTL_LOCALE[language];
}
