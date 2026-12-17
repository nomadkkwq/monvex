import { useMemo, useState } from 'react';
import { View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { ASSET_GROUPS, getAsset, type Fiat } from '@/config';
import { useBalances } from '@/services/balances';
import { fiatValue, formatFiat } from '@/services/fx';
import { isSpam, useHistory } from '@/services/history';
import { usePrices, type PriceData } from '@/services/prices';
import { useSettings } from '@/store/settings';
import { BarChart, Card, Donut, Glass, Screen, Segmented, Txt } from '@/ui/components';
import { Appear, CountText } from '@/ui/motion';
import { radius, space, useTheme } from '@/ui/theme';
import { txKind } from '@/ui/TxList';
import { useLocale } from '@/ui/useLocale';
import type { Tx } from '@/core/types';

type Period = 7 | 30;
type Category = 'in' | 'out' | 'buy' | 'sell' | 'swap' | 'fees';

const DAY = 86_400_000;

function valueOf(tx: Tx, prices: PriceData | null | undefined, currency: Fiat) {
  return fiatValue(tx.assetId, BigInt(tx.raw), prices, currency) ?? 0;
}

function SummaryCard({ icon, label, value, tone, currency, locale, delay }: { icon: keyof typeof Ionicons.glyphMap; label: string; value: number; tone: 'success' | 'highlight' | 'text'; currency: Fiat; locale: string; delay: number }) {
  const { colors } = useTheme();
  const color = tone === 'text' ? colors.text : colors[tone];
  return (
    <Appear delay={delay} style={{ flex: 1 }}>
      <Glass radius={radius.md} style={{ padding: space(4), gap: space(3) }}>
        <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: color + '22', alignItems: 'center', justifyContent: 'center' }}>
          <Ionicons name={icon} size={16} color={color} />
        </View>
        <View style={{ gap: 2 }}>
          <Txt variant="caption" color="textMuted">
            {label}
          </Txt>
          <CountText weight="700" style={{ fontSize: 18, letterSpacing: -0.3 }} numberOfLines={1} adjustsFontSizeToFit value={value} format={(v) => formatFiat(v, currency, locale)} />
        </View>
      </Glass>
    </Appear>
  );
}

export default function Analytics() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const currency = useSettings((s) => s.currency);
  const prices = usePrices();
  const { items } = useHistory();
  const { balances } = useBalances();
  const [period, setPeriod] = useState<Period>(7);

  const data = useMemo(() => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const start = today.getTime() - (period - 1) * DAY;
    const bars = Array.from({ length: period }, (_, i) => {
      const d = new Date(start + i * DAY);
      return { label: period === 7 ? d.toLocaleDateString(locale, { weekday: 'short' }).replace('.', '') : String(d.getDate()), a: 0, b: 0 };
    });
    const cats: Record<Category, number> = { in: 0, out: 0, buy: 0, sell: 0, swap: 0, fees: 0 };
    let count = 0;
    for (const tx of items) {
      if (tx.timestamp < start || tx.status === 'failed' || isSpam(tx)) continue;
      const kind = txKind(tx);
      if (kind === 'swapIn') continue;
      const v = valueOf(tx, prices.data, currency);
      const idx = Math.min(period - 1, Math.floor((tx.timestamp - start) / DAY));
      count++;
      if (kind === 'in' || kind === 'buy') {
        bars[idx].a += v;
        cats[kind] += v;
      } else if (kind === 'out' || kind === 'sell' || kind === 'self') {
        bars[idx].b += v;
        cats[kind === 'sell' ? 'sell' : 'out'] += v;
      } else if (kind === 'swapOut') {
        cats.swap += v;
      }
      if (tx.fee && tx.direction !== 'in') {
        const feeAsset = tx.feeAssetId ?? getAsset(tx.assetId)!.feeAsset;
        cats.fees += fiatValue(feeAsset, BigInt(tx.fee), prices.data, currency) ?? 0;
      }
    }
    return { bars, cats, count, inflow: cats.in + cats.buy, outflow: cats.out + cats.sell };
  }, [items, prices.data, currency, period, locale]);

  const palette = [colors.highlight, '#7C8CF8', '#3DD68C', '#F5B53D', '#E26BD3'];
  const allocation = ASSET_GROUPS.map((g, i) => ({
    symbol: g.symbol,
    color: palette[i % palette.length],
    value: g.assets.reduce((sum, a) => {
      const raw = balances.find((b) => b.assetId === a.id)?.raw;
      return sum + (raw ? fiatValue(a.id, raw, prices.data, currency) ?? 0 : 0);
    }, 0),
  }));
  const total = allocation.reduce((s, a) => s + a.value, 0);

  const categories: { key: Category; label: string; icon: keyof typeof Ionicons.glyphMap }[] = [
    { key: 'in', label: t('analytics.cat_in'), icon: 'arrow-down' },
    { key: 'out', label: t('analytics.cat_out'), icon: 'arrow-up' },
    { key: 'buy', label: t('analytics.cat_buy'), icon: 'add' },
    { key: 'sell', label: t('analytics.cat_sell'), icon: 'cash-outline' },
    { key: 'swap', label: t('analytics.cat_swap'), icon: 'swap-horizontal' },
    { key: 'fees', label: t('analytics.cat_fees'), icon: 'flash-outline' },
  ];
  const catMax = Math.max(1e-9, ...categories.map((c) => data.cats[c.key]));

  return (
    <Screen tabs title={t('analytics.title')} contentStyle={{ gap: space(4) }}>
      <Segmented<Period>
        options={[
          { value: 7, label: t('analytics.week') },
          { value: 30, label: t('analytics.month') },
        ]}
        value={period}
        onChange={setPeriod}
      />

      <View style={{ flexDirection: 'row', gap: space(3) }}>
        <SummaryCard icon="arrow-down" label={t('analytics.inflow')} value={data.inflow} tone="success" currency={currency} locale={locale} delay={0} />
        <SummaryCard icon="arrow-up" label={t('analytics.outflow')} value={data.outflow} tone="highlight" currency={currency} locale={locale} delay={60} />
      </View>
      <View style={{ flexDirection: 'row', gap: space(3) }}>
        <SummaryCard icon="flash-outline" label={t('analytics.fees')} value={data.cats.fees} tone="text" currency={currency} locale={locale} delay={120} />
        <Appear delay={180} style={{ flex: 1 }}>
          <Glass radius={radius.md} style={{ padding: space(4), gap: space(3) }}>
            <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="list-outline" size={16} color={colors.text} />
            </View>
            <View style={{ gap: 2 }}>
              <Txt variant="caption" color="textMuted">
                {t('analytics.count')}
              </Txt>
              <CountText weight="700" style={{ fontSize: 18 }} value={data.count} format={(v) => String(Math.round(v))} />
            </View>
          </Glass>
        </Appear>
      </View>

      <Appear delay={220}>
        <Card style={{ gap: space(4) }}>
          <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
            <Txt weight="600">{t('analytics.cashflow')}</Txt>
            <View style={{ flexDirection: 'row', gap: space(3) }}>
              {[
                { c: colors.success, l: t('analytics.inflow') },
                { c: colors.highlight, l: t('analytics.outflow') },
              ].map((x) => (
                <View key={x.l} style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
                  <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: x.c }} />
                  <Txt variant="caption" color="textMuted">
                    {x.l}
                  </Txt>
                </View>
              ))}
            </View>
          </View>
          <BarChart bars={data.bars} colorA={colors.success} colorB={colors.highlight} animateKey={`p${period}`} />
        </Card>
      </Appear>

      <Appear delay={280}>
        <Card style={{ gap: space(4) }}>
          <Txt weight="600">{t('analytics.allocation')}</Txt>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(5) }}>
            <Donut segments={total > 0 ? allocation.map((a) => ({ value: a.value, color: a.color })) : [{ value: 1, color: colors.surface3 }]} size={132} thickness={16} animateKey="alloc">
              <Txt variant="caption" color="textMuted">
                {t('analytics.total')}
              </Txt>
              <Txt weight="700" style={{ fontSize: 14 }} numberOfLines={1}>
                {formatFiat(total, currency, locale)}
              </Txt>
            </Donut>
            <View style={{ flex: 1, gap: space(2.5) }}>
              {allocation.map((a) => (
                <View key={a.symbol} style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
                  <View style={{ width: 10, height: 10, borderRadius: 3, backgroundColor: a.color }} />
                  <Txt weight="600" style={{ flex: 1 }}>
                    {a.symbol}
                  </Txt>
                  <Txt variant="caption" color="textMuted">
                    {total > 0 ? `${((a.value / total) * 100).toFixed(1)}%` : '—'}
                  </Txt>
                </View>
              ))}
            </View>
          </View>
        </Card>
      </Appear>

      <Appear delay={340}>
        <Card style={{ gap: space(3) }}>
          <Txt weight="600">{t('analytics.byType')}</Txt>
          {categories.map((c) => {
            const v = data.cats[c.key];
            return (
              <View key={c.key} style={{ gap: space(1.5) }}>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
                  <Ionicons name={c.icon} size={14} color={colors.textMuted} />
                  <Txt variant="caption" style={{ flex: 1 }}>
                    {c.label}
                  </Txt>
                  <Txt variant="caption" weight="600">
                    {formatFiat(v, currency, locale)}
                  </Txt>
                </View>
                <View style={{ height: 6, borderRadius: 3, backgroundColor: colors.surface3, overflow: 'hidden' }}>
                  <View style={{ width: `${(v / catMax) * 100}%`, height: 6, borderRadius: 3, backgroundColor: c.key === 'in' || c.key === 'buy' ? colors.success : c.key === 'fees' ? colors.warning : colors.highlight }} />
                </View>
              </View>
            );
          })}
        </Card>
      </Appear>

      <Txt variant="caption" color="textFaint" align="center">
        {t('analytics.note')}
      </Txt>
    </Screen>
  );
}
