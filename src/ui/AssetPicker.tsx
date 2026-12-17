import { useState } from 'react';
import { Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { assetGroups, type AssetId } from '@/config';
import { useBalances } from '@/services/balances';
import { fiatValue, formatCrypto } from '@/services/fx';
import { usePrices } from '@/services/prices';
import { useSettings } from '@/store/settings';
import { AssetRow, Card, Divider, NetworkChip, Txt } from './components';
import { networkLabel } from './components/AssetRow';
import { haptics } from './haptics';
import { radius, space, useTheme } from './theme';
import { useLocale } from './useLocale';

export function AssetPicker({ onPick, mode }: { onPick: (id: AssetId) => void; mode: 'send' | 'receive' }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const { byId } = useBalances();
  const prices = usePrices();
  const currency = useSettings((s) => s.currency);
  const [open, setOpen] = useState<string | null>(null);

  return (
    <View style={{ gap: space(3), paddingTop: space(2) }}>
      <Card style={{ paddingVertical: space(1) }}>
        {assetGroups().map((g, gi) => {
          const first = g.assets[0];
          const multi = g.assets.length > 1;
          const disabled = mode === 'send' && g.assets.every((a) => !a.canSend);
          const raw = g.assets.reduce<bigint | null>((sum, a) => (sum === null || byId(a.id).raw === null ? null : sum + (byId(a.id).raw as bigint)), 0n);
          return (
            <View key={g.symbol} style={{ opacity: disabled ? 0.5 : 1 }}>
              {gi > 0 ? <Divider /> : null}
              <AssetRow
                assetId={first.id}
                raw={raw}
                loading={g.assets.some((a) => byId(a.id).loading)}
                fiat={raw !== null ? fiatValue(first.id, raw, prices.data, currency) : null}
                subtitle={multi ? t('picker.networks', { count: g.assets.length }) : undefined}
                hideNetwork={multi}
                onPress={
                  disabled
                    ? undefined
                    : () => {
                        if (multi) setOpen((o) => (o === g.symbol ? null : g.symbol));
                        else onPick(first.id);
                      }
                }
                right={
                  disabled ? (
                    <Txt variant="caption" color="textMuted" weight="600">
                      {t('common.soon')}
                    </Txt>
                  ) : multi ? (
                    <Ionicons name={open === g.symbol ? 'chevron-up' : 'chevron-down'} size={18} color={colors.textMuted} />
                  ) : undefined
                }
              />
              {multi && open === g.symbol ? (
                <View style={{ gap: space(2), paddingBottom: space(3), paddingStart: 50 }}>
                  <Txt variant="caption" color="textMuted">
                    {t('picker.chooseNetwork')}
                  </Txt>
                  {g.assets.map((a) => (
                    <Pressable
                      key={a.id}
                      accessibilityRole="button"
                      accessibilityLabel={`${a.symbol} ${a.network}`}
                      onPress={() => {
                        haptics.tap();
                        onPick(a.id);
                      }}
                      style={({ pressed }) => ({
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: space(2),
                        padding: space(3),
                        borderRadius: radius.sm,
                        backgroundColor: colors.surface2,
                        borderWidth: 1,
                        borderColor: colors.border,
                        opacity: pressed ? 0.7 : 1,
                      })}
                    >
                      <NetworkChip text={networkLabel(a)} />
                      <Txt weight="500" style={{ flex: 1 }} numberOfLines={1}>
                        {a.network.split(' · ')[0]}
                      </Txt>
                      <Txt variant="caption" color="textMuted">
                        {byId(a.id).raw !== null ? formatCrypto(byId(a.id).raw as bigint, a.id, locale) : '—'}
                      </Txt>
                    </Pressable>
                  ))}
                </View>
              ) : null}
            </View>
          );
        })}
      </Card>
    </View>
  );
}
