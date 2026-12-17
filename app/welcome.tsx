import { useState } from 'react';
import { Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { APP_NAME } from '@/config';
import { LANGUAGES, useSettings } from '@/store/settings';
import { Button, ListRow, Logo, Screen, Sheet, Txt } from '@/ui/components';
import { LANGUAGE_NAMES, useChangeLanguage } from '@/ui/language';
import { radius, space, useTheme } from '@/ui/theme';

export default function Welcome() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const language = useSettings((s) => s.language);
  const changeLanguage = useChangeLanguage();
  const [langOpen, setLangOpen] = useState(false);
  const [termsOpen, setTermsOpen] = useState(false);

  return (
    <Screen
      right={
        <Pressable
          accessibilityRole="button"
          accessibilityLabel={t('settings.language')}
          onPress={() => setLangOpen(true)}
          style={{ flexDirection: 'row', alignItems: 'center', gap: 4, paddingHorizontal: space(3), paddingVertical: space(1.5), borderRadius: radius.pill, backgroundColor: colors.surface2 }}
        >
          <Ionicons name="globe-outline" size={16} color={colors.text} />
          <Txt variant="caption" weight="600">
            {language.toUpperCase()}
          </Txt>
        </Pressable>
      }
      footer={
        <View style={{ gap: space(3) }}>
          <Button title={t('welcome.create')} onPress={() => router.push('/create/warning')} />
          <Button title={t('welcome.import')} variant="secondary" onPress={() => router.push('/import')} />
          <Pressable accessibilityRole="link" onPress={() => setTermsOpen(true)} style={{ paddingTop: space(2) }}>
            <Txt variant="caption" color="textMuted" align="center">
              {t('welcome.terms')} <Txt variant="caption" color="highlight">{t("welcome.termsLink")}</Txt>
            </Txt>
          </Pressable>
        </View>
      }
    >
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: space(4), paddingVertical: space(10) }}>
        <Logo size={112} />
        <Txt variant="h1" align="center">
          {APP_NAME}
        </Txt>
        <Txt color="textMuted" align="center">
          {t('welcome.subtitle')}
        </Txt>
      </View>
      <Sheet visible={langOpen} onClose={() => setLangOpen(false)} title={t('settings.language')}>
        {LANGUAGES.map((l) => (
          <ListRow
            key={l}
            label={LANGUAGE_NAMES[l]}
            chevron={false}
            right={l === language ? <Ionicons name="checkmark" size={22} color={colors.highlight} /> : null}
            onPress={() => {
              setLangOpen(false);
              changeLanguage(l);
            }}
          />
        ))}
      </Sheet>
      <Sheet visible={termsOpen} onClose={() => setTermsOpen(false)} title={t('legal.termsTitle')}>
        <Txt color="textMuted">{t('legal.stub')}</Txt>
        <Button title={t('common.close')} variant="secondary" onPress={() => setTermsOpen(false)} style={{ marginTop: space(5) }} />
      </Sheet>
    </Screen>
  );
}
