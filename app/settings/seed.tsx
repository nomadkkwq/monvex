import { useEffect, useState } from 'react';
import { View } from 'react-native';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { logSecurity } from '@/store/securityLog';
import { readMnemonicWords } from '@/security/vault';
import { useAuthorize } from '@/ui/AuthProvider';
import { Banner, Button, Checkbox, Screen, SeedGrid, Txt } from '@/ui/components';
import { space } from '@/ui/theme';
import { useSecureScreen } from '@/ui/useSecureScreen';

export default function ShowSeed() {
  const { t } = useTranslation();
  const authorize = useAuthorize();
  useSecureScreen('settings-seed');
  const [step, setStep] = useState<'auth' | 'warning' | 'phrase'>('auth');
  const [ack, setAck] = useState(false);
  const [words, setWords] = useState<string[] | null>(null);
  const [hidden, setHidden] = useState(true);

  useEffect(() => {
    authorize({ reason: t('showSeed.authReason'), allowBiometrics: false }).then((ok) => (ok ? setStep('warning') : router.back()));
    return () => setWords(null);
  }, []);

  const reveal = async () => {
    logSecurity('seed_viewed');
    setWords(await readMnemonicWords());
    setStep('phrase');
  };

  if (step === 'auth') return <Screen back>{null}</Screen>;

  if (step === 'warning') {
    return (
      <Screen back title={t('showSeed.title')} footer={<Button title={t('showSeed.show')} disabled={!ack} onPress={reveal} />}>
        <View style={{ gap: space(4), paddingTop: space(2) }}>
          <Banner kind="warning" title={t('showSeed.warningTitle')} text={t('showSeed.warningText')} />
          <Checkbox checked={ack} onChange={setAck} label={t('showSeed.ack')} />
        </View>
      </Screen>
    );
  }

  return (
    <Screen
      back
      title={t('showSeed.title')}
      footer={
        <Button
          title={t('result.done')}
          onPress={() => {
            setWords(null);
            router.back();
          }}
        />
      }
    >
      <View style={{ gap: space(4), paddingTop: space(2) }}>
        <Txt color="textMuted">{t('seed.instructions')}</Txt>
        {words ? <SeedGrid words={words} hidden={hidden} onReveal={() => setHidden(false)} /> : null}
        <Banner kind="warning" text={t('seed.noPhoto')} />
      </View>
    </Screen>
  );
}
