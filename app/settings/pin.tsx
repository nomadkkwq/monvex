import { useEffect, useState } from 'react';
import { ActivityIndicator, View } from 'react-native';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { isWeakPin, setPin as savePin } from '@/security/pin';
import { logSecurity } from '@/store/securityLog';
import { PinPad, Screen, Txt, useToast } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { PinVerify } from '@/ui/PinVerify';
import { space, useTheme } from '@/ui/theme';

export default function ChangePin() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const toast = useToast();
  const [step, setStep] = useState<'current' | 'new' | 'confirm' | 'saving'>('current');
  const [first, setFirst] = useState('');
  const [pin, setPin] = useState('');
  const [errorKey, setErrorKey] = useState(0);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    if (pin.length !== SECURITY.pinLength) return;
    if (step === 'new') {
      if (isWeakPin(pin)) {
        haptics.error();
        setErrorKey((k) => k + 1);
        setMessage(t('pin.weak'));
        setPin('');
        return;
      }
      setFirst(pin);
      setPin('');
      setMessage(null);
      setStep('confirm');
      return;
    }
    if (step === 'confirm') {
      if (pin !== first) {
        haptics.error();
        setErrorKey((k) => k + 1);
        setMessage(t('pin.mismatch'));
        setPin('');
        setFirst('');
        setStep('new');
        return;
      }
      setStep('saving');
      savePin(pin)
        .then(() => {
          haptics.success();
          logSecurity('pin_changed');
          toast(t('changePin.done'));
          router.back();
        })
        .catch(() => {
          setMessage(t('errors.generic'));
          setStep('new');
        })
        .finally(() => {
          setPin('');
          setFirst('');
        });
    }
  }, [pin]);

  return (
    <Screen back title={t('changePin.title')} scroll={false}>
      {step === 'current' ? (
        <PinVerify title={t('changePin.current')} onSuccess={() => setStep('new')} />
      ) : step === 'saving' ? (
        <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
          <ActivityIndicator size="large" color={colors.highlight} />
        </View>
      ) : (
        <View style={{ flex: 1, justifyContent: 'space-between', paddingVertical: space(6) }}>
          <View style={{ gap: space(2), alignItems: 'center' }}>
            <Txt variant="h2" align="center">
              {step === 'new' ? t('changePin.new') : t('pin.confirmTitle')}
            </Txt>
            <Txt color={message ? 'danger' : 'textMuted'} align="center">
              {message ?? (step === 'new' ? t('pin.setSubtitle') : t('pin.confirmSubtitle'))}
            </Txt>
          </View>
          <PinPad value={pin} onChange={setPin} errorKey={errorKey} />
        </View>
      )}
    </Screen>
  );
}
