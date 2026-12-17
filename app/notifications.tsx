import { useEffect, useState } from 'react';
import { View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { getAsset } from '@/config';
import { formatCrypto } from '@/services/fx';
import { findContact, useContacts } from '@/store/contacts';
import { useNotifications, type Note, type NoteKind } from '@/store/notifications';
import { Button, Card, Divider, Screen, Txt } from '@/ui/components';
import { space, useTheme } from '@/ui/theme';
import { shortAddress } from '@/ui/TxList';
import { useLocale } from '@/ui/useLocale';

const ICON: Record<NoteKind, keyof typeof Ionicons.glyphMap> = {
  in: 'arrow-down',
  out: 'arrow-up',
  swap: 'swap-horizontal',
  buy: 'add',
  sell: 'cash-outline',
  failed: 'alert-circle-outline',
};

function NoteRow({ note }: { note: Note }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const contacts = useContacts((s) => s.contacts);
  const asset = getAsset(note.assetId)!;
  const amount = formatCrypto(BigInt(note.raw), note.assetId, locale);
  const toAmount = note.toAssetId && note.toRaw ? formatCrypto(BigInt(note.toRaw), note.toAssetId, locale) : '';
  const title = note.kind === 'swap' ? t('notifications.swap', { from: amount, to: toAmount }) : t(`notifications.${note.kind}`, { amount });
  const contact = note.counterparty ? findContact(contacts, asset.chain, note.counterparty) : undefined;
  const sub = contact?.name ?? (note.counterparty ? shortAddress(note.counterparty) : asset.network);
  const tone = note.kind === 'in' || note.kind === 'buy' ? colors.success : note.kind === 'failed' ? colors.danger : colors.text;
  const when = new Date(note.ts).toLocaleString(locale, { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
  return (
    <View style={{ flexDirection: 'row', gap: space(3), paddingVertical: space(3), alignItems: 'center' }}>
      <View style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={ICON[note.kind]} size={18} color={tone} />
      </View>
      <View style={{ flex: 1, gap: 3 }}>
        <Txt weight="600">{title}</Txt>
        <Txt variant="caption" color="textMuted" numberOfLines={1}>
          {sub} · {when}
        </Txt>
      </View>
      {!note.read ? <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: colors.highlight }} /> : null}
    </View>
  );
}

export default function Notifications() {
  const { t } = useTranslation();
  const items = useNotifications((s) => s.items);
  const clear = useNotifications((s) => s.clear);
  const markAllRead = useNotifications((s) => s.markAllRead);
  const [snapshot] = useState(items);

  useEffect(() => {
    markAllRead();
  }, [items.length, markAllRead]);

  const list = items.map((n) => snapshot.find((s) => s.id === n.id) ?? n);

  return (
    <Screen back title={t('notifications.title')}>
      <View style={{ gap: space(4), paddingTop: space(2) }}>
        {list.length === 0 ? (
          <View style={{ alignItems: 'center', gap: space(2), paddingVertical: space(14) }}>
            <Ionicons name="notifications-off-outline" size={36} color="#8B9098" />
            <Txt color="textMuted" align="center">
              {t('notifications.empty')}
            </Txt>
          </View>
        ) : (
          <>
            <Card style={{ paddingVertical: space(1) }}>
              {list.map((n, i) => (
                <View key={n.id}>
                  {i > 0 ? <Divider /> : null}
                  <NoteRow note={n} />
                </View>
              ))}
            </Card>
            <Button title={t('notifications.clear')} variant="secondary" icon="trash-outline" onPress={clear} />
          </>
        )}
      </View>
    </Screen>
  );
}
