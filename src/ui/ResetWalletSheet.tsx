import { useState } from 'react';
import { View } from 'react-native';
import { router } from 'expo-router';
import { useQueryClient } from '@tanstack/react-query';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { onboardingDraft } from '@/security/draft';
import { wipeVault } from '@/security/vault';
import { useSession } from '@/store/session';
import { useSettings } from '@/store/settings';
import { useContacts } from '@/store/contacts';
import { useSecurityLog } from '@/store/securityLog';
import { useNotifications } from '@/store/notifications';
import { useWallet } from '@/store/wallet';
import { useAuthorize } from './AuthProvider';
import { Banner, Button, Field, Sheet, Txt } from './components';
import { haptics } from './haptics';
import { space } from './theme';

type Props = { visible: boolean; onClose: () => void; forgotPin?: boolean };

const RESET_WORDS = new Set(Object.values(SECURITY.resetWords).map((w) => w.toLocaleUpperCase()));

export function ResetWalletSheet({ visible, onClose, forgotPin }: Props) {
  const { t } = useTranslation();
  const authorize = useAuthorize();
  const queryClient = useQueryClient();
  const language = useSettings((s) => s.language);
  const [word, setWord] = useState('');
  const [busy, setBusy] = useState(false);
  const expected = SECURITY.resetWords[language] ?? 'DELETE';
  const valid = RESET_WORDS.has(word.trim().toLocaleUpperCase());

  const close = () => {
    setWord('');
    onClose();
  };

  const reset = async () => {
    if (!valid) return;
    if (!forgotPin) {
      close();
      const ok = await authorize({ reason: t('reset.pinReason'), allowBiometrics: false });
      if (!ok) return;
    }
    setBusy(true);
    await wipeVault();
    onboardingDraft.clear();
    useWallet.getState().reset();
    useNotifications.getState().reset();
    useContacts.getState().reset();
    useSecurityLog.getState().reset();
    useSettings.getState().reset();
    queryClient.clear();
    useSession.getState().lock();
    useSession.getState().setWalletExists(false);
    haptics.warning();
    setBusy(false);
    close();
    router.replace('/welcome');
  };

  return (
    <Sheet visible={visible} onClose={close} title={forgotPin ? t('reset.forgotTitle') : t('reset.title')}>
      <View style={{ gap: space(4) }}>
        <Txt color="textMuted">{forgotPin ? t('reset.forgotText') : t('reset.text')}</Txt>
        <Banner kind="warning" text={t('reset.warning')} />
        <Field
          label={t('reset.typeWord', { word: expected })}
          value={word}
          onChangeText={setWord}
          autoCapitalize="characters"
          autoCorrect={false}
          placeholder={expected}
        />
        <Button title={t('reset.confirm')} variant="danger" disabled={!valid} loading={busy} onPress={reset} />
        <Button title={t('common.cancel')} variant="secondary" onPress={close} />
      </View>
    </Sheet>
  );
}
