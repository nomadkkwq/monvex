import { useState } from 'react';
import { View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { createMnemonic } from '@/core/mnemonic';
import { onboardingDraft } from '@/security/draft';
import { Banner, Button, Checkbox, Screen, Txt } from '@/ui/components';
import { space, useTheme } from '@/ui/theme';

export default function CreateWarning() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [checks, setChecks] = useState([false, false, false]);
  const [error, setError] = useState(false);
  const all = checks.every(Boolean);

  const proceed = () => {
    try {
      onboardingDraft.setMnemonic(createMnemonic());
      router.push('/create/seed');
    } catch {
      setError(true);
    }
  };

  return (
    <Screen back footer={<Button title={t('createWarning.show')} disabled={!all} onPress={proceed} />}>
      <View style={{ alignItems: 'center', gap: space(3), paddingVertical: space(6) }}>
        <Ionicons name="key-outline" size={48} color={colors.warning} />
        <Txt variant="h1" align="center">
          {t('createWarning.title')}
        </Txt>
      </View>
      <View style={{ gap: space(3) }}>
        {(['c1', 'c2', 'c3'] as const).map((k, i) => (
          <Checkbox key={k} label={t(`createWarning.${k}`)} checked={checks[i]} onChange={(v) => setChecks((c) => c.map((x, j) => (j === i ? v : x)))} />
        ))}
        {error ? <Banner kind="error" text={t('errors.noSecureRandom')} /> : null}
      </View>
    </Screen>
  );
}
