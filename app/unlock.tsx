import { useCallback, useEffect, useState } from 'react';
import { BackHandler, View } from 'react-native';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { APP_NAME } from '@/config';
import { authenticateBiometric } from '@/security/biometrics';
import { logSecurity } from '@/store/securityLog';
import { getLockState } from '@/security/pin';
import { useSession } from '@/store/session';
import { Button, Logo, Screen } from '@/ui/components';
import { PinVerify } from '@/ui/PinVerify';
import { ResetWalletSheet } from '@/ui/ResetWalletSheet';
import { space } from '@/ui/theme';
import { useBiometrics } from '@/ui/useBiometrics';

export default function Unlock() {
  const { t } = useTranslation();
  const bio = useBiometrics();
  const [forgotOpen, setForgotOpen] = useState(false);

  const done = useCallback((method: 'pin' | 'bio') => {
    logSecurity(method === 'bio' ? 'unlock_bio' : 'unlock_pin');
    useSession.getState().unlock();
    if (router.canGoBack()) router.back();
    else router.replace('/(tabs)');
  }, []);

  const tryBiometric = useCallback(async () => {
    const { lockedUntil } = await getLockState();
    if (lockedUntil) return;
    if (await authenticateBiometric(t('unlock.bioPrompt', { app: APP_NAME }), t('common.usePin'))) done('bio');
  }, [done, t]);

  useEffect(() => {
    if (bio.ready && bio.enabled) tryBiometric();
  }, [bio.ready, bio.enabled]);

  useEffect(() => {
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      BackHandler.exitApp();
      return true;
    });
    return () => sub.remove();
  }, []);

  return (
    <Screen scroll={false}>
      <View style={{ alignItems: 'center', paddingTop: space(6) }}>
        <Logo size={56} />
      </View>
      <PinVerify
        title={t('unlock.title')}
        onSuccess={() => done('pin')}
        biometricKind={bio.enabled ? bio.support.kind : null}
        onBiometric={bio.enabled ? tryBiometric : undefined}
      />
      <Button title={t('unlock.forgot')} variant="ghost" onPress={() => setForgotOpen(true)} />
      <ResetWalletSheet visible={forgotOpen} onClose={() => setForgotOpen(false)} forgotPin />
    </Screen>
  );
}
