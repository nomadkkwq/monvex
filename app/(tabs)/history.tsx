import { useState } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { listAssets, assetGroups } from '@/config';
import { isSpam, useHistory } from '@/services/history';
import { useSettings } from '@/store/settings';
import { Banner, Button, Screen, Skeleton, Txt, Toggle } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { TxGroups, txKind } from '@/ui/TxList';

type TypeFilter = 'all' | 'in' | 'out' | 'swap' | 'ramp';

function FilterChip({ label, active, onPress }: { label: string; active: boolean; onPress: () => void }) {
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
      style={{ paddingVertical: 7, paddingHorizontal: space(3.5), borderRadius: radius.pill, backgroundColor: active ? colors.accent : colors.surface2, borderWidth: 1, borderColor: active ? colors.accent : colors.border }}
    >
      <Txt variant="caption" weight="600" style={{ color: active ? colors.accentText : colors.textMuted }}>
        {label}
      </Txt>
    </Pressable>
  );
}

export default function History() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [type, setType] = useState<TypeFilter>('all');
  const [symbol, setSymbol] = useState<string | null>(null);
  const showHidden = useSettings((s) => s.showHiddenTx);
  const setShowHidden = useSettings((s) => s.setShowHiddenTx);
  const { items, loading, errorAssets, refreshing, refetch } = useHistory();

  const matchesType = (k: ReturnType<typeof txKind>) =>
    type === 'all' || (type === 'in' && k === 'in') || (type === 'out' && (k === 'out' || k === 'self')) || (type === 'swap' && (k === 'swapIn' || k === 'swapOut')) || (type === 'ramp' && (k === 'buy' || k === 'sell'));
  const filtered = items.filter((tx) => (!symbol || listAssets().find((a) => a.id === tx.assetId)?.symbol === symbol) && matchesType(txKind(tx)));
  const hiddenCount = filtered.filter(isSpam).length;
  const visible = showHidden ? filtered : filtered.filter((tx) => !isSpam(tx));

  const types: { value: TypeFilter; label: string }[] = [
    { value: 'all', label: t('history.all') },
    { value: 'in', label: t('history.filterIn') },
    { value: 'out', label: t('history.filterOut') },
    { value: 'swap', label: t('history.filterSwap') },
    { value: 'ramp', label: t('history.filterRamp') },
  ];

  return (
    <Screen tabs title={t('history.title')} refreshing={refreshing} onRefresh={refetch}>
      <View style={{ gap: space(3) }}>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: space(2) }}>
          {types.map((o) => (
            <FilterChip key={o.value} label={o.label} active={type === o.value} onPress={() => setType(o.value)} />
          ))}
        </ScrollView>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: space(2) }}>
          <FilterChip label={t('history.allAssets')} active={!symbol} onPress={() => setSymbol(null)} />
          {assetGroups().map((g) => (
            <FilterChip key={g.symbol} label={g.symbol} active={symbol === g.symbol} onPress={() => setSymbol(g.symbol)} />
          ))}
        </ScrollView>
        <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
          <Txt variant="caption" color="textMuted" style={{ flex: 1 }}>
            {t('history.showHidden')}
            {hiddenCount ? ` (${hiddenCount})` : ''}
          </Txt>
          <Toggle
            accessibilityLabel={t('history.showHidden')}
            value={showHidden}
            onValueChange={setShowHidden}
            trackColor={{ true: colors.highlight, false: colors.surface3 }}
            thumbColor="#FFFFFF"
          />
        </View>
        {errorAssets.length ? (
          <Banner kind="warning" text={t('history.partialError', { assets: [...new Set(errorAssets.map((id) => listAssets().find((a) => a.id === id)!.symbol))].join(', ') })}>
            <Button title={t('common.retry')} icon="refresh" variant="secondary" compact onPress={refetch} />
          </Banner>
        ) : null}
        {loading && items.length === 0 ? (
          <View style={{ gap: space(3), paddingTop: space(3) }}>
            {[0, 1, 2, 3].map((i) => (
              <Skeleton key={i} height={52} />
            ))}
          </View>
        ) : (
          <TxGroups items={visible} emptyText={errorAssets.length === listAssets().length ? t('history.loadFailed') : t('history.empty')} />
        )}
      </View>
    </Screen>
  );
}
