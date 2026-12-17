import { useState } from 'react';
import { View } from 'react-native';
import Constants from 'expo-constants';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { APP_NAME, FIATS, type Fiat } from '@/config';
import { useAppMode } from '@/env/mode';
import { useContacts } from '@/store/contacts';
import { useNotifications } from '@/store/notifications';
import { LANGUAGES, useSettings, type ThemeMode } from '@/store/settings';
import { Button, Section, ListRow, Screen, Segmented, Sheet, Txt, Toggle } from '@/ui/components';
import { LANGUAGE_NAMES, useChangeLanguage } from '@/ui/language';
import { ResetWalletSheet } from '@/ui/ResetWalletSheet';
import { space, useTheme } from '@/ui/theme';

export default function Settings() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const s = useSettings();
  const changeLanguage = useChangeLanguage();
  const contactsCount = useContacts((c) => c.contacts.length);
  const mode = useAppMode((m) => m.mode);
  const notifyEnabled = useNotifications((n) => n.enabled);
  const setNotifyEnabled = useNotifications((n) => n.setEnabled);
  const [sheet, setSheet] = useState<null | 'language' | 'currency' | 'legal'>(null);
  const [resetOpen, setResetOpen] = useState(false);

  return (
    <Screen tabs title={t('settings.title')}>
      <Section title={t('settings.general')}>
        <ListRow icon="options-outline" label={t('settings.mode')} value={mode} onPress={() => router.push('/settings/mode')} />
        <ListRow icon="language-outline" label={t('settings.language')} value={LANGUAGE_NAMES[s.language]} onPress={() => setSheet('language')} />
        <ListRow icon="cash-outline" label={t('settings.currency')} value={s.currency} onPress={() => setSheet('currency')} />
        <View style={{ paddingVertical: space(3), gap: space(2) }}>
          <Txt>{t('settings.theme')}</Txt>
          <Segmented<ThemeMode>
            options={[
              { value: 'dark', label: t('settings.themeDark') },
              { value: 'light', label: t('settings.themeLight') },
              { value: 'system', label: t('settings.themeSystem') },
            ]}
            value={s.theme}
            onChange={s.setTheme}
          />
        </View>
      </Section>

      <Section title={t('settings.payments')}>
        <ListRow icon="people-outline" label={t('contacts.title')} value={contactsCount ? String(contactsCount) : undefined} onPress={() => router.push('/contacts')} />
        <ListRow
          icon="notifications-outline"
          label={t('settings.notifications')}
          chevron={false}
          right={<Toggle value={notifyEnabled} onValueChange={setNotifyEnabled} trackColor={{ true: colors.highlight, false: colors.surface3 }} thumbColor="#FFFFFF" accessibilityLabel={t('settings.notifications')} />}
        />
      </Section>

      <Section title={t('settings.security')}>
        <ListRow icon="shield-checkmark-outline" label={t('security.title')} value={t('security.rowHint')} onPress={() => router.push('/security')} />
        <ListRow icon="key-outline" label={t('settings.showSeed')} onPress={() => router.push('/settings/seed')} />
      </Section>

      <Section title={t('settings.about')}>
        <ListRow icon="information-circle-outline" label={APP_NAME} value={`v${Constants.expoConfig?.version ?? '0.1.0'}`} chevron={false} />
        <ListRow icon="git-network-outline" label={t('settings.network')} value={mode === 'DEMO' ? t('settings.networkDemo') : t('settings.networkTest')} chevron={false} />
        <ListRow icon="document-text-outline" label={t('legal.termsTitle')} onPress={() => setSheet('legal')} />
        <ListRow icon="shield-checkmark-outline" label={t('legal.privacyTitle')} onPress={() => setSheet('legal')} />
      </Section>

      <Button title={t('settings.deleteWallet')} variant="danger" icon="trash-outline" onPress={() => setResetOpen(true)} />
      <ResetWalletSheet visible={resetOpen} onClose={() => setResetOpen(false)} />

      <Sheet visible={sheet === 'language'} onClose={() => setSheet(null)} title={t('settings.language')}>
        {LANGUAGES.map((l) => (
          <ListRow
            key={l}
            label={LANGUAGE_NAMES[l]}
            chevron={false}
            right={l === s.language ? <Ionicons name="checkmark" size={22} color={colors.highlight} /> : null}
            onPress={() => {
              setSheet(null);
              changeLanguage(l);
            }}
          />
        ))}
      </Sheet>
      <Sheet visible={sheet === 'currency'} onClose={() => setSheet(null)} title={t('settings.currency')}>
        {FIATS.map((f: Fiat) => (
          <ListRow
            key={f}
            label={`${f} · ${t(`currency.${f}`)}`}
            chevron={false}
            right={f === s.currency ? <Ionicons name="checkmark" size={22} color={colors.highlight} /> : null}
            onPress={() => {
              s.setCurrency(f);
              setSheet(null);
            }}
          />
        ))}
      </Sheet>
      <Sheet visible={sheet === 'legal'} onClose={() => setSheet(null)} title={t('legal.termsTitle')}>
        <Txt color="textMuted">{t('legal.stub')}</Txt>
        <Button title={t('common.close')} variant="secondary" onPress={() => setSheet(null)} style={{ marginTop: space(5) }} />
      </Sheet>
    </Screen>
  );
}
