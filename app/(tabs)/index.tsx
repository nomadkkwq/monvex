import { useMemo, useState } from 'react';
import { Linking, Pressable, ScrollView, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { APP_NAME, listAssets, assetGroups, FAUCETS, getAsset } from '@/config';
import { isDemo } from '@/env/mode';
import { useBalances } from '@/services/balances';
import { CHART_RANGES, usePortfolioChart, type ChartRange } from '@/services/chart';
import { fiatValue, formatCrypto, formatFiat, formatPercent } from '@/services/fx';
import { isSpam, useHistory } from '@/services/history';
import { usePrices } from '@/services/prices';
import { useUnreadCount } from '@/store/notifications';
import { useSettings } from '@/store/settings';
import { AssetRow, Banner, Button, Card, Divider, Glass, IconButton, LineChart, Logo, Screen, Skeleton, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { TxRow, TxDetailsSheet } from '@/ui/TxList';
import { useLocale } from '@/ui/useLocale';
import Animated, { ZoomIn } from 'react-native-reanimated';
import { Appear, CountText } from '@/ui/motion';
import type { Tx } from '@/core/types';

function Chip({ label, active, onPress }: { label: string; active: boolean; onPress: () => void }) {
  const { colors } = useTheme();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected: active }}
      accessibilityLabel={label}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={{
        paddingVertical: 6,
        paddingHorizontal: space(3),
        borderRadius: radius.pill,
        backgroundColor: active ? colors.accent : colors.surface2,
        borderWidth: 1,
        borderColor: active ? colors.accent : colors.border,
      }}
    >
      <Txt variant="caption" weight="600" style={{ color: active ? colors.accentText : colors.textMuted }}>
        {label}
      </Txt>
    </Pressable>
  );
}

function Action({ icon, label, onPress, primary }: { icon: keyof typeof Ionicons.glyphMap; label: string; onPress: () => void; primary?: boolean }) {
  const { colors } = useTheme();
  const fg = primary ? colors.highlightText : colors.text;
  const body = (
    <View style={{ alignItems: 'center', justifyContent: 'center', gap: 6, paddingVertical: space(3) }}>
      <View
        style={{
          width: 34,
          height: 34,
          borderRadius: 17,
          alignItems: 'center',
          justifyContent: 'center',
          backgroundColor: primary ? '#FFFFFF26' : colors.surface3,
        }}
      >
        <Ionicons name={icon} size={18} color={fg} />
      </View>
      <Txt variant="caption" weight="600" numberOfLines={1} style={{ color: fg }}>
        {label}
      </Txt>
    </View>
  );
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={label}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => ({ flex: 1, opacity: pressed ? 0.8 : 1, transform: [{ scale: pressed ? 0.97 : 1 }] })}
    >
      {primary ? <View style={{ borderRadius: radius.md, backgroundColor: colors.highlight }}>{body}</View> : <Glass radius={radius.md}>{body}</Glass>}
    </Pressable>
  );
}

function SectionTitle({ title, action, onAction }: { title: string; action?: string; onAction?: () => void }) {
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: space(2) }}>
      <Txt weight="600" style={{ fontSize: 16 }}>
        {title}
      </Txt>
      {action && onAction ? (
        <Pressable accessibilityRole="button" accessibilityLabel={action} onPress={onAction} hitSlop={8}>
          <Txt variant="caption" weight="600" color="textMuted">
            {action}
          </Txt>
        </Pressable>
      ) : null}
    </View>
  );
}

export default function Home() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const currency = useSettings((s) => s.currency);
  const hidden = useSettings((s) => s.hideBalances);
  const toggleHidden = useSettings((s) => s.toggleHideBalances);
  const unread = useUnreadCount();
  const { balances, anyError, loading, refreshing, refetch } = useBalances();
  const prices = usePrices();
  const history = useHistory();
  const [focus, setFocus] = useState<string | null>(null);
  const [range, setRange] = useState<ChartRange>('1W');
  const [scrub, setScrub] = useState<number | null>(null);
  const [selectedTx, setSelectedTx] = useState<Tx | null>(null);

  const focusGroup = focus ? assetGroups().find((g) => g.symbol === focus) ?? null : null;
  const focusAsset = focusGroup?.assets[0] ?? null;

  const totals = useMemo(() => {
    const scope = focusGroup ? balances.filter((b) => focusGroup.assets.some((a) => a.id === b.assetId)) : balances;
    let total = 0;
    let before = 0;
    let units = 0n;
    let complete = true;
    for (const b of scope) {
      if (b.raw === null) {
        complete = false;
        continue;
      }
      units += b.raw;
      const v = fiatValue(b.assetId, b.raw, prices.data, currency);
      if (v === null) {
        complete = false;
        continue;
      }
      total += v;
      const ch = prices.data?.change24h[getAsset(b.assetId)!.coingeckoId] ?? 0;
      before += v / (1 + ch / 100);
    }
    const diff = total - before;
    return { total, units, diff, pct: before > 0 ? (diff / before) * 100 : focusAsset ? prices.data?.change24h[focusAsset.coingeckoId] ?? 0 : 0, complete };
  }, [balances, prices.data, currency, focusGroup, focusAsset]);

  const chart = usePortfolioChart(range, balances.map((b) => ({ assetId: b.assetId, raw: b.raw })), prices.data, currency, focusAsset?.id ?? null);

  const allLoaded = balances.every((b) => b.raw !== null && !b.error);
  const empty = allLoaded && balances.every((b) => b.raw === 0n);
  const noPrices = !prices.data;
  const mask = (s: string) => (hidden ? '••••••' : s);
  const up = totals.diff >= 0 && totals.pct >= 0;
  const recent = history.items.filter((tx) => !isSpam(tx)).slice(0, 4);

  const scrubValue = scrub !== null ? chart.values[scrub] : null;
  const scrubTime =
    scrub !== null
      ? new Date(chart.times[scrub]).toLocaleString(locale, range === '1D' ? { hour: '2-digit', minute: '2-digit' } : { day: 'numeric', month: 'short', ...(range === '1Y' ? { year: 'numeric' } : {}) })
      : null;

  return (
    <Screen tabs refreshing={refreshing} onRefresh={refetch} contentStyle={{ gap: space(5) }}>
      <Appear>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingTop: space(2) }}>
        <View style={{ width: 42, height: 42, borderRadius: 21, backgroundColor: colors.surface2, borderWidth: 1, borderColor: colors.border, alignItems: 'center', justifyContent: 'center' }}>
          <Logo size={22} />
        </View>
        <View style={{ flex: 1 }}>
          <Txt weight="600" style={{ fontSize: 16 }}>
            {t('home.walletName')}
          </Txt>
          <Txt variant="caption" color="textMuted">
            {APP_NAME} · {isDemo() ? t('home.demoWallet') : t('home.testnetWallet')}
          </Txt>
        </View>
        <IconButton round name="scan-outline" size={20} label={t('pay.scanTitle')} onPress={() => router.push({ pathname: '/scan', params: { mode: 'pay' } })} />
        <View>
          <IconButton round name="notifications-outline" size={20} label={t('notifications.title')} onPress={() => router.push('/notifications')} />
          {unread ? (
            <Animated.View entering={ZoomIn.springify()} key={unread} style={{ position: 'absolute', top: -2, end: -2, minWidth: 18, height: 18, borderRadius: 9, backgroundColor: colors.highlight, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 4, borderWidth: 2, borderColor: colors.bg }}>
              <Txt style={{ color: '#FFFFFF', fontSize: 10, lineHeight: 12 }} weight="700">
                {unread > 9 ? '9+' : unread}
              </Txt>
            </Animated.View>
          ) : null}
        </View>
      </View>
      </Appear>

      <Appear delay={70}>
      <Glass glow style={{ padding: space(5), gap: space(4) }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
          <Txt variant="caption" weight="600" color="textMuted" style={{ letterSpacing: 1, textTransform: 'uppercase' }}>
            {focusGroup ? t('home.balanceOf', { symbol: focusGroup.symbol }) : t('home.totalBalance')}
          </Txt>
          <IconButton
            round
            name={hidden ? 'eye-off-outline' : 'eye-outline'}
            size={18}
            label={hidden ? t('home.showBalance') : t('home.hideBalance')}
            onPress={toggleHidden}
            color="textMuted"
          />
        </View>
        <View style={{ gap: space(1.5) }}>
          {loading || (prices.isLoading && noPrices) ? (
            <Skeleton width={220} height={46} />
          ) : focusGroup ? (
            <>
              <Txt variant="balance" numberOfLines={1} adjustsFontSizeToFit>
                {mask(formatCrypto(totals.units, focusGroup.assets[0].id, locale))}
              </Txt>
              <Txt color="textMuted" weight="500">
                {mask(noPrices ? '—' : `≈ ${formatFiat(totals.total, currency, locale)}`)}
              </Txt>
            </>
          ) : (
            hidden || noPrices ? (
              <Txt variant="balance" numberOfLines={1}>
                {mask('—')}
              </Txt>
            ) : (
              <CountText variant="balance" numberOfLines={1} adjustsFontSizeToFit value={totals.total} format={(v) => formatFiat(v, currency, locale)} />
            )
          )}
          {prices.data && totals.complete ? (
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 3, paddingHorizontal: 8, paddingVertical: 3, borderRadius: radius.pill, backgroundColor: (up ? colors.success : colors.danger) + '1F' }}>
                <Ionicons name={up ? 'trending-up' : 'trending-down'} size={13} color={up ? colors.success : colors.danger} />
                <Txt variant="caption" weight="600" color={up ? 'success' : 'danger'}>
                  {formatPercent(totals.pct, locale)}
                </Txt>
              </View>
              <Txt variant="caption" color="textMuted">
                {hidden || focusGroup ? '' : `${totals.diff > 0 ? '+' : ''}${formatFiat(totals.diff, currency, locale)} · `}
                {t('home.24h')}
              </Txt>
            </View>
          ) : null}
        </View>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: space(2) }}>
          <Chip label={t('home.all')} active={!focus} onPress={() => setFocus(null)} />
          {assetGroups().map((g) => (
            <Chip key={g.symbol} label={g.symbol} active={focus === g.symbol} onPress={() => setFocus(g.symbol)} />
          ))}
        </ScrollView>
      </Glass>
      </Appear>

      <Appear delay={140} style={{ flexDirection: 'row', gap: space(2) }}>
        <Action primary icon="arrow-up" label={t('home.send')} onPress={() => router.push('/send')} />
        <Action icon="arrow-down" label={t('home.receive')} onPress={() => router.push('/receive')} />
        <Action icon="add" label={t('home.buy')} onPress={() => router.push('/buy')} />
        <Action icon="swap-horizontal" label={t('home.swap')} onPress={() => router.push('/swap')} />
      </Appear>

      {anyError ? <Banner kind="warning" text={balances.some((b) => b.raw !== null) ? t('home.offline') : t('home.offlineNoData')} /> : null}
      {prices.isError && !prices.data ? <Banner kind="warning" text={t('home.noPrices')} /> : null}

      {empty ? (
        <Card style={{ gap: space(3) }}>
          <Txt variant="h2">{isDemo() ? t('demo.emptyTitle') : t('home.emptyTitle')}</Txt>
          <Txt color="textMuted">{isDemo() ? t('demo.emptyText') : t('home.emptyText')}</Txt>
          {isDemo() ? (
            <Button title={t('home.buy')} icon="add" variant="accent" onPress={() => router.push('/buy')} />
          ) : (
            FAUCETS.map((f) => <Button key={f.id} title={f.label} variant="secondary" icon="open-outline" onPress={() => Linking.openURL(f.url)} />)
          )}
        </Card>
      ) : null}

      <Appear delay={210}>
      <Card style={{ paddingHorizontal: 0, paddingBottom: space(3), gap: space(3) }}>
        <View style={{ paddingHorizontal: space(4), gap: 2 }}>
          <Txt variant="caption" color="textMuted" weight="500">
            {scrubTime ?? (focusAsset ? t('home.priceOf', { symbol: focusAsset.symbol }) : t('home.portfolio'))}
          </Txt>
          {chart.loading ? (
            <Skeleton width={160} height={22} />
          ) : chart.empty ? (
            <Txt color="textMuted">{t('home.chartEmpty')}</Txt>
          ) : (
            <View style={{ flexDirection: 'row', alignItems: 'baseline', gap: space(2), flexWrap: 'wrap' }}>
              <Txt weight="700" style={{ fontSize: 20, letterSpacing: -0.4 }}>
                {mask(formatFiat(scrubValue ?? chart.values[chart.values.length - 1] ?? 0, currency, locale))}
              </Txt>
              {scrub === null ? (
                <Txt variant="caption" weight="600" color={chart.change >= 0 ? 'success' : 'danger'}>
                  {formatPercent(chart.changePct, locale)} {t(`home.period.${range}`)}
                </Txt>
              ) : null}
            </View>
          )}
        </View>
        <View style={{ paddingHorizontal: space(2) }}>
          <LineChart values={chart.empty || chart.error ? Array.from({ length: 30 }, (_, i) => Math.sin(i / 4) * 0.2 + 1) : chart.values} height={150} color={chart.empty || chart.error ? colors.textFaint : colors.highlight} onScrub={chart.empty || chart.error ? undefined : setScrub} />
        </View>
        <View style={{ flexDirection: 'row', gap: space(1.5), paddingHorizontal: space(4), justifyContent: 'space-between' }}>
          {CHART_RANGES.map((r) => (
            <View key={r} style={{ flex: 1 }}>
              <Pressable
                accessibilityRole="button"
                accessibilityState={{ selected: r === range }}
                accessibilityLabel={t(`home.range.${r}`)}
                onPress={() => {
                  haptics.tap();
                  setRange(r);
                }}
                style={{ alignItems: 'center', paddingVertical: 7, borderRadius: radius.pill, backgroundColor: r === range ? colors.surface3 : 'transparent' }}
              >
                <Txt variant="caption" weight="600" color={r === range ? 'text' : 'textMuted'}>
                  {t(`home.range.${r}`)}
                </Txt>
              </Pressable>
            </View>
          ))}
        </View>
        {chart.error ? (
          <Pressable accessibilityRole="button" onPress={chart.retry} style={{ flexDirection: 'row', alignItems: 'center', gap: space(1.5), paddingHorizontal: space(4) }}>
            <Ionicons name="refresh" size={13} color={colors.warning} />
            <Txt variant="caption" style={{ color: colors.warning, fontSize: 11, flex: 1 }}>
              {t('home.chartError')}
            </Txt>
          </Pressable>
        ) : !chart.loading && !chart.empty && !chart.live ? (
          <Txt variant="caption" color="textFaint" style={{ paddingHorizontal: space(4), fontSize: 11 }}>
            {t('home.chartDemo')}
          </Txt>
        ) : null}
      </Card>
      </Appear>

      <Appear delay={280}>
        <SectionTitle title={t('home.assets')} />
        <Card style={{ paddingVertical: space(1) }}>
          {listAssets().map((a, i) => {
            const b = balances.find((x) => x.assetId === a.id)!;
            return (
              <View key={a.id}>
                {i > 0 ? <Divider /> : null}
                <AssetRow
                  assetId={a.id}
                  raw={b.raw}
                  fiat={b.raw !== null ? fiatValue(a.id, b.raw, prices.data, currency) : null}
                  change={prices.data?.change24h[a.coingeckoId] ?? null}
                  loading={b.loading}
                  error={b.error}
                  onPress={() => router.push({ pathname: '/asset/[id]', params: { id: a.id } })}
                />
              </View>
            );
          })}
        </Card>
      </Appear>

      <Appear delay={350}>
        <SectionTitle title={t('home.recent')} action={t('home.seeAll')} onAction={() => router.navigate('/history')} />
        <Card style={{ paddingVertical: space(1) }}>
          {recent.length === 0 ? (
            <Txt color="textMuted" align="center" style={{ paddingVertical: space(5) }}>
              {history.loading ? t('common.loading') : t('home.noActivity')}
            </Txt>
          ) : (
            recent.map((tx, i) => (
              <Appear key={`${tx.assetId}:${tx.hash}:${tx.direction}`} delay={i * 60}>
                {i > 0 ? <Divider /> : null}
                <TxRow tx={tx} onPress={() => setSelectedTx(tx)} />
              </Appear>
            ))
          )}
        </Card>
      </Appear>
      <TxDetailsSheet tx={selectedTx} onClose={() => setSelectedTx(null)} />
    </Screen>
  );
}
