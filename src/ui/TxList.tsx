import { useMemo, useState } from 'react';
import { Linking, Platform, Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import * as Clipboard from 'expo-clipboard';
import { useTranslation } from 'react-i18next';
import { EXPLORER, getAsset } from '@/config';
import { isDemo } from '@/env/mode';
import { RAMP_COUNTERPARTY, SWAP_COUNTERPARTY, isInternalCounterparty } from '@/demo/ledger';
import { findContact, useContacts } from '@/store/contacts';
import type { Tx } from '@/core/types';
import { formatCrypto } from '@/services/fx';
import { Button, Card, Divider, Sheet, Txt, useToast } from './components';
import { haptics } from './haptics';
import { Appear } from './motion';
import { MONO_FONT, radius, space, useTheme } from './theme';
import { useLocale } from './useLocale';

export const shortAddress = (a: string, n = 6) => (a.length > n * 2 + 3 ? `${a.slice(0, n)}…${a.slice(-n)}` : a);

function dayKey(ts: number) {
  const d = new Date(ts);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
}

export function groupByDay(items: Tx[], locale: string, labels: { today: string; yesterday: string }) {
  const today = dayKey(Date.now());
  const yesterday = today - 86_400_000;
  const groups: { key: number; title: string; items: Tx[] }[] = [];
  for (const tx of items) {
    const key = dayKey(tx.timestamp);
    let g = groups.find((x) => x.key === key);
    if (!g) {
      const title =
        key === today ? labels.today : key === yesterday ? labels.yesterday : new Date(key).toLocaleDateString(locale, { day: 'numeric', month: 'long', year: 'numeric' });
      g = { key, title, items: [] };
      groups.push(g);
    }
    g.items.push(tx);
  }
  return groups;
}

export type TxKind = 'in' | 'out' | 'self' | 'swapIn' | 'swapOut' | 'buy' | 'sell';

export function txKind(tx: Tx): TxKind {
  if (tx.counterparty === SWAP_COUNTERPARTY) return tx.direction === 'in' ? 'swapIn' : 'swapOut';
  if (tx.counterparty === RAMP_COUNTERPARTY) return tx.direction === 'in' ? 'buy' : 'sell';
  return tx.direction === 'self' ? 'self' : tx.direction === 'in' ? 'in' : 'out';
}

const KIND_ICON: Record<TxKind, keyof typeof Ionicons.glyphMap> = {
  in: 'arrow-down',
  out: 'arrow-up',
  self: 'repeat',
  swapIn: 'swap-horizontal',
  swapOut: 'swap-horizontal',
  buy: 'add',
  sell: 'cash-outline',
};

export function txTitle(tx: Tx, t: (k: string) => string) {
  const kind = txKind(tx);
  if (kind === 'swapIn' || kind === 'swapOut') return t('history.swap');
  if (kind === 'buy') return t('history.buy');
  if (kind === 'sell') return t('history.sell');
  return kind === 'self' ? t('history.self') : kind === 'in' ? t('history.received') : t('history.sent');
}

export function StatusBadge({ status }: { status: Tx['status'] }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const tone = status === 'failed' ? colors.danger : status === 'pending' ? colors.warning : colors.success;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4, paddingHorizontal: 7, paddingVertical: 2, borderRadius: radius.pill, backgroundColor: tone + '1F' }}>
      <View style={{ width: 5, height: 5, borderRadius: 3, backgroundColor: tone }} />
      <Txt variant="caption" weight="600" style={{ color: tone, fontSize: 10.5 }}>
        {t(`history.status.${status}`)}
      </Txt>
    </View>
  );
}

export function TxRow({ tx, onPress }: { tx: Tx; onPress: () => void }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const contacts = useContacts((s) => s.contacts);
  const kind = txKind(tx);
  const positive = kind === 'in' || kind === 'swapIn' || kind === 'buy';
  const sign = kind === 'self' ? '' : positive ? '+' : '−';
  const title = txTitle(tx, t);
  const asset = getAsset(tx.assetId)!;
  const contact = tx.counterparty ? findContact(contacts, asset.chain, tx.counterparty) : undefined;
  const sub = contact ? contact.name : tx.counterparty && !isInternalCounterparty(tx.counterparty) ? shortAddress(tx.counterparty) : asset.network;
  const time = new Date(tx.timestamp).toLocaleTimeString(locale, { hour: '2-digit', minute: '2-digit' });
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={`${title} ${sign}${formatCrypto(BigInt(tx.raw), tx.assetId, locale)} ${t(`history.status.${tx.status}`)}`}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => ({ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3), opacity: pressed ? 0.6 : 1 })}
    >
      <View style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
        <Ionicons name={KIND_ICON[kind]} size={18} color={positive ? colors.success : colors.text} />
      </View>
      <View style={{ flex: 1, gap: 3 }}>
        <Txt weight="600" numberOfLines={1}>
          {title}
        </Txt>
        <Txt variant="caption" color="textMuted" numberOfLines={1}>
          {sub} · {time}
        </Txt>
      </View>
      <View style={{ alignItems: 'flex-end', gap: 4 }}>
        <Txt weight="600" color={positive ? 'success' : 'text'}>
          {sign}
          {formatCrypto(BigInt(tx.raw), tx.assetId, locale)}
        </Txt>
        <StatusBadge status={tx.status} />
      </View>
    </Pressable>
  );
}

export function TxDetailsSheet({ tx, onClose }: { tx: Tx | null; onClose: () => void }) {
  const { t } = useTranslation();
  const locale = useLocale();
  const toast = useToast();
  if (!tx) return null;
  const asset = getAsset(tx.assetId)!;
  const feeAsset = getAsset(tx.feeAssetId ?? asset.feeAsset)!;
  const rows: [string, string, boolean?][] = [
    [t('tx.type'), txTitle(tx, t)],
    [t('tx.amount'), formatCrypto(BigInt(tx.raw), tx.assetId, locale)],
    [t('tx.status'), t(`history.status.${tx.status}`)],
    [t('tx.date'), new Date(tx.timestamp).toLocaleString(locale)],
    [t('tx.network'), asset.network],
    [tx.direction === 'in' ? t('tx.from') : t('tx.to'), tx.counterparty || '—', true],
  ];
  if (tx.fee) rows.push([t('tx.fee'), formatCrypto(BigInt(tx.fee), feeAsset.id, locale)]);
  return (
    <Sheet visible={!!tx} onClose={onClose} title={t('tx.title')}>
      <View style={{ gap: space(3) }}>
        {rows.map(([k, v, mono]) => (
          <View key={k} style={{ gap: 2 }}>
            <Txt variant="caption" color="textMuted">
              {k}
            </Txt>
            <Txt variant={mono ? 'mono' : 'body'} selectable>
              {v}
            </Txt>
          </View>
        ))}
        <Card style={{ gap: space(2) }}>
          <Txt variant="caption" color="textMuted">
            {t('tx.hash')}
          </Txt>
          <Txt style={{ fontFamily: Platform.select(MONO_FONT), fontSize: 13 }} selectable>
            {tx.hash}
          </Txt>
          <Button
            title={t('common.copy')}
            variant="secondary"
            icon="copy-outline"
            onPress={async () => {
              await Clipboard.setStringAsync(tx.hash);
              toast(t('tx.hashCopied'));
            }}
          />
        </Card>
        {isDemo() ? (
          <Txt variant="caption" color="textMuted" align="center">
            {t('tx.demoHash')}
          </Txt>
        ) : (
          <Button title={t('tx.openExplorer')} icon="open-outline" onPress={() => Linking.openURL(EXPLORER.tx(asset.chain, tx.hash))} />
        )}
      </View>
    </Sheet>
  );
}

export function TxGroups({ items, emptyText }: { items: Tx[]; emptyText: string }) {
  const { t } = useTranslation();
  const locale = useLocale();
  const [selected, setSelected] = useState<Tx | null>(null);
  const groups = useMemo(() => groupByDay(items, locale, { today: t('history.today'), yesterday: t('history.yesterday') }), [items, locale, t]);
  return (
    <View>
      {groups.length === 0 ? (
        <Txt color="textMuted" align="center" style={{ paddingVertical: space(10) }}>
          {emptyText}
        </Txt>
      ) : null}
      {groups.map((g, gi) => (
        <Appear key={g.key} delay={Math.min(gi, 6) * 60} style={{ marginBottom: space(4) }}>
          <Txt variant="caption" color="textMuted" weight="600" style={{ marginBottom: space(2) }}>
            {g.title}
          </Txt>
          <Card style={{ paddingVertical: space(1) }}>
            {g.items.map((tx, i) => (
              <View key={`${tx.assetId}:${tx.hash}:${tx.direction}`}>
                {i > 0 ? <Divider /> : null}
                <TxRow tx={tx} onPress={() => setSelected(tx)} />
              </View>
            ))}
          </Card>
        </Appear>
      ))}
      <TxDetailsSheet tx={selected} onClose={() => setSelected(null)} />
    </View>
  );
}
