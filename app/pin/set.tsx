import { useEffect, useState } from 'react';
import { Redirect, router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { onboardingDraft } from '@/security/draft';
import { isWeakPin } from '@/security/pin';
import { PinPad, Screen, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { space } from '@/ui/theme';
import { View } from 'react-native';

export default function PinSet() {
  const { t } = useTranslation();
  const [pin, setPin] = useState('');
  const [errorKey, setErrorKey] = useState(0);
  const [weak, setWeak] = useState(false);

  useEffect(() => {
    if (pin.length !== SECURITY.pinLength) return;
    if (isWeakPin(pin)) {
      haptics.error();
      setWeak(true);
      setErrorKey((k) => k + 1);
      setPin('');
      return;
    }
    onboardingDraft.setPin(pin);
    setPin('');
    router.push('/pin/confirm');
  }, [pin]);

  if (!onboardingDraft.hasMnemonic()) return <Redirect href="/welcome" />;

  return (
    <Screen back scroll={false}>
      <View style={{ flex: 1, justifyContent: 'space-between', paddingVertical: space(6) }}>
        <View style={{ gap: space(2), alignItems: 'center' }}>
          <Txt variant="h2" align="center">
            {t('pin.setTitle')}
          </Txt>
          <Txt color={weak ? 'danger' : 'textMuted'} align="center">
            {weak ? t('pin.weak') : t('pin.setSubtitle')}
          </Txt>
        </View>
        <PinPad
          value={pin}
          onChange={(v) => {
            setWeak(false);
            setPin(v);
          }}
          errorKey={errorKey}
        />
      </View>
    </Screen>
  );
}
