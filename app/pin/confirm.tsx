import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, View } from 'react-native';
import { Redirect, router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { deriveAddresses } from '@/core/derive';
import { onboardingDraft } from '@/security/draft';
import { setPin as savePin } from '@/security/pin';
import { saveMnemonic, wipeVault, withSeed } from '@/security/vault';
import { useSession } from '@/store/session';
import { useContacts } from '@/store/contacts';
import { logSecurity, useSecurityLog } from '@/store/securityLog';
import { useNotifications } from '@/store/notifications';
import { useWallet } from '@/store/wallet';
import { Banner, PinPad, Screen, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { space, useTheme } from '@/ui/theme';

export default function PinConfirm() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [pin, setPin] = useState('');
  const [errorKey, setErrorKey] = useState(0);
  const [mismatch, setMismatch] = useState(false);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);
  const firstPin = useRef<string | null>(onboardingDraft.peekPin());

  useEffect(() => {
    if (pin.length !== SECURITY.pinLength || busy) return;
    if (pin !== firstPin.current) {
      haptics.error();
      setMismatch(true);
      setErrorKey((k) => k + 1);
      setPin('');
      return;
    }
    setBusy(true);
    (async () => {
      const mnemonic = onboardingDraft.takeMnemonic();
      onboardingDraft.clear();
      if (!mnemonic) throw new Error('NO_DRAFT');
      await wipeVault();
      await saveMnemonic(mnemonic);
      await savePin(pin);
      const addresses = await withSeed((seed) => deriveAddresses(seed));
      useWallet.getState().reset();
      useNotifications.getState().reset();
      useContacts.getState().reset();
      useWallet.getState().setAddresses(addresses);
      firstPin.current = null;
      useSession.getState().setWalletExists(true);
      useSecurityLog.getState().reset();
      logSecurity('created');
      useSession.getState().unlock();
      haptics.success();
      router.replace('/biometrics');
    })().catch(async () => {
      await wipeVault().catch(() => {});
      onboardingDraft.clear();
      setFailed(true);
      setBusy(false);
    });
  }, [pin]);

  if (!firstPin.current && !busy && !failed) return <Redirect href="/welcome" />;

  return (
    <Screen back={!busy} scroll={false}>
      <View style={{ flex: 1, justifyContent: 'space-between', paddingVertical: space(6) }}>
        <View style={{ gap: space(2), alignItems: 'center' }}>
          <Txt variant="h2" align="center">
            {t('pin.confirmTitle')}
          </Txt>
          <Txt color={mismatch ? 'danger' : 'textMuted'} align="center">
            {mismatch ? t('pin.mismatch') : t('pin.confirmSubtitle')}
          </Txt>
        </View>
        {failed ? (
          <Banner kind="error" text={t('pin.createFailed')} />
        ) : busy ? (
          <View style={{ alignItems: 'center', gap: space(3) }}>
            <ActivityIndicator size="large" color={colors.highlight} />
            <Txt color="textMuted">{t('pin.creating')}</Txt>
          </View>
        ) : (
          <PinPad
            value={pin}
            onChange={(v) => {
              setMismatch(false);
              setPin(v);
            }}
            errorKey={errorKey}
          />
        )}
      </View>
    </Screen>
  );
}
