import { useEffect, useState } from 'react';
import { View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { authenticateBiometric, getBiometricSupport, setBiometricsEnabled, type BiometricSupport } from '@/security/biometrics';
import { Banner, Button, Screen, Txt } from '@/ui/components';
import { space, useTheme } from '@/ui/theme';

export default function Biometrics() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [support, setSupport] = useState<BiometricSupport | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    getBiometricSupport().then((s) => {
      setSupport(s);
      if (!s.available) router.replace('/(tabs)');
    });
  }, []);

  const finish = () => router.replace('/(tabs)');

  const enable = async () => {
    const ok = await authenticateBiometric(t('biometrics.prompt'), t('common.cancel'));
    if (!ok) {
      setFailed(true);
      return;
    }
    await setBiometricsEnabled(true);
    finish();
  };

  if (!support?.available) return <Screen>{null}</Screen>;
  const name = support.kind === 'face' ? t('biometrics.face') : t('biometrics.finger');

  return (
    <Screen
      footer={
        <View style={{ gap: space(3) }}>
          <Button title={t('biometrics.enable')} onPress={enable} />
          <Button title={t('biometrics.later')} variant="secondary" onPress={finish} />
        </View>
      }
    >
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: space(4), paddingVertical: space(10) }}>
        <Ionicons name={support.kind === 'face' ? 'scan-outline' : 'finger-print'} size={88} color={colors.highlight} />
        <Txt variant="h1" align="center">
          {t('biometrics.title', { name })}
        </Txt>
        <Txt color="textMuted" align="center">
          {t('biometrics.subtitle')}
        </Txt>
        {failed ? <Banner kind="error" text={t('biometrics.failed')} /> : null}
      </View>
    </Screen>
  );
}
