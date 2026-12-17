import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, Linking, Platform, View } from 'react-native';
import { Redirect, router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import * as Clipboard from 'expo-clipboard';
import { useQueryClient } from '@tanstack/react-query';
import { useTranslation } from 'react-i18next';
import type { TFunction } from 'i18next';
import { EXPLORER, getAsset } from '@/config';
import { DEMO_LEDGER } from '@/demo/device';
import { toBaseUnits } from '@/core/amount';
import { addressFor, sendAsset } from '@/core/chains';
import { ChainError } from '@/core/types';
import { logger } from '@/security/logger';
import { formatCrypto } from '@/services/fx';
import { useSend, type SendIntent } from '@/store/send';
import { findContact, useContacts } from '@/store/contacts';
import { useNotifications } from '@/store/notifications';
import { useWallet } from '@/store/wallet';
import { SuccessMark } from '@/ui/motion';
import { Button, Card, Screen, Txt, useToast } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { MONO_FONT, space, useTheme } from '@/ui/theme';
import { useLocale } from '@/ui/useLocale';

type State = { kind: 'sending' } | { kind: 'sent'; hash: string } | { kind: 'error'; message: string };

function errorText(e: unknown, t: TFunction): string {
  const code = e instanceof ChainError ? e.code : '';
  if (code === 'NETWORK' || code.startsWith('HTTP_') || code === 'RATE_LIMIT') return t('result.errors.network');
  if (code === 'INSUFFICIENT_FUNDS' || code === 'CONTRACT_VALIDATE_ERROR') return t('send.errors.insufficientWithFee');
  if (code.startsWith('TX_')) return t('result.errors.tampered');
  if (code === 'KEY_MISMATCH' || code === 'NO_WALLET') return t('result.errors.key');
  if (e instanceof ChainError && e.message && e.message !== code) return t('result.errors.rejectedWith', { message: e.message.slice(0, 160) });
  return t('result.errors.rejected');
}

export default function SendResult() {
  const [intent] = useState<SendIntent | null>(() => useSend.getState().peekIntent());
  if (!intent) return <Redirect href="/(tabs)" />;
  return <ResultInner intent={intent} />;
}

function ResultInner({ intent }: { intent: SendIntent }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const toast = useToast();
  const queryClient = useQueryClient();
  const [state, setState] = useState<State>({ kind: 'sending' });
  const asset = getAsset(intent.assetId)!;
  const amount = toBaseUnits(intent.amount, asset.decimals);
  const started = useRef(false);
  const contacts = useContacts((c) => c.contacts);
  const savedContact = findContact(contacts, asset.chain, intent.to);

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    if (useSend.getState().takeIntent() !== intent) {
      setState({ kind: 'error', message: t('result.errors.rejected') });
      return;
    }
    const { addresses, addPending, addRecipient } = useWallet.getState();
    const from = addressFor(asset.id, addresses!);
    sendAsset(asset.id, from, intent.to, amount, intent.fee)
      .then((hash) => {
        haptics.success();
        addPending({ hash, assetId: asset.id, direction: 'out', raw: amount.toString(), counterparty: intent.to, timestamp: Date.now(), status: 'pending', local: true, fee: intent.fee.fee.toString(), feeAssetId: intent.fee.feeAssetId });
        addRecipient(asset.chain, intent.to);
        useSend.getState().setDraft(null);
        setState({ kind: 'sent', hash });
        const notes = useNotifications.getState();
        if (notes.enabled) notes.add({ id: `out:${hash}`, kind: 'out', assetId: asset.id, raw: amount.toString(), counterparty: intent.to });
        setTimeout(() => queryClient.invalidateQueries({ queryKey: ['balance'] }), 3000);
      })
      .catch((e) => {
        logger.warn('send failed', e instanceof ChainError ? e.code : 'unknown');
        haptics.error();
        setState({ kind: 'error', message: errorText(e, t) });
        const notes = useNotifications.getState();
        if (notes.enabled) notes.add({ id: `failed:${Date.now()}`, kind: 'failed', assetId: asset.id, raw: amount.toString(), counterparty: intent.to });
      });
  }, []);

  const done = () => router.replace('/(tabs)');

  return (
    <Screen
      footer={
        state.kind === 'sending' ? null : state.kind === 'sent' ? (
          <View style={{ gap: space(3) }}>
            {DEMO_LEDGER ? null : <Button title={t('result.openExplorer')} icon="open-outline" variant="secondary" onPress={() => Linking.openURL(EXPLORER.tx(asset.chain, state.hash))} />}
            {savedContact ? null : (
              <Button
                title={t('contacts.saveRecipient')}
                icon="person-add-outline"
                variant="secondary"
                onPress={() => router.push({ pathname: '/contacts/edit', params: { address: intent.to, chain: asset.chain } })}
              />
            )}
            <Button title={t('result.done')} onPress={done} />
          </View>
        ) : (
          <View style={{ gap: space(3) }}>
            <Button title={t('result.retry')} onPress={() => router.replace('/send/confirm')} />
            <Button title={t('common.cancel')} variant="secondary" onPress={done} />
          </View>
        )
      }
    >
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: space(4), paddingVertical: space(10) }}>
        {state.kind === 'sending' ? (
          <ActivityIndicator size="large" color={colors.highlight} />
        ) : (
          state.kind === 'sent' ? <SuccessMark /> : <Ionicons name="close-circle" size={88} color={colors.danger} />
        )}
        <Txt variant="h1" align="center" accessibilityLiveRegion="polite">
          {state.kind === 'sending' ? t('result.sending') : state.kind === 'sent' ? t('result.sent') : t('result.error')}
        </Txt>
        <Txt color="textMuted" align="center">
          {formatCrypto(amount, asset.id, locale)} → {savedContact?.name ?? `${intent.to.slice(0, 8)}…${intent.to.slice(-6)}`}
        </Txt>
        {state.kind === 'error' ? (
          <Txt color="danger" align="center">
            {state.message}
          </Txt>
        ) : null}
        {state.kind === 'sent' ? (
          <Card style={{ alignSelf: 'stretch', gap: space(2) }}>
            <Txt variant="caption" color="textMuted">
              {t('tx.hash')}
            </Txt>
            <Txt selectable style={{ fontFamily: Platform.select(MONO_FONT), fontSize: 13 }}>
              {state.hash}
            </Txt>
            <Button
              title={t('common.copy')}
              variant="secondary"
              icon="copy-outline"
              onPress={async () => {
                await Clipboard.setStringAsync(state.hash);
                toast(t('tx.hashCopied'));
              }}
            />
            <Txt variant="caption" color="textMuted">
              {t('result.pendingNote')}
            </Txt>
          </Card>
        ) : null}
      </View>
    </Screen>
  );
}
