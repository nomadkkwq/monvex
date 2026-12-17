import type { ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { getAsset, type AssetConfig, type AssetId } from '@/config';
import { formatCrypto, formatFiat, formatPercent } from '@/services/fx';
import { useSettings } from '@/store/settings';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { useLocale } from '../useLocale';
import { AssetIcon } from './AssetIcon';
import { Skeleton } from './Skeleton';
import { Txt } from './Txt';

export const networkLabel = (a: AssetConfig) => a.standard ?? a.network.split(' ').slice(1).join(' ') ?? a.network;

export function NetworkChip({ text }: { text: string }) {
  const { colors } = useTheme();
  return (
    <View style={{ paddingHorizontal: 6, paddingVertical: 1, borderRadius: radius.xs, backgroundColor: colors.surface3 }}>
      <Txt variant="caption" weight="500" color="textMuted" style={{ fontSize: 10.5 }}>
        {text}
      </Txt>
    </View>
  );
}

type Props = {
  assetId: AssetId;
  raw?: bigint | null;
  fiat?: number | null;
  change?: number | null;
  loading?: boolean;
  error?: boolean;
  onPress?: () => void;
  right?: ReactNode;
  subtitle?: string;
  hideNetwork?: boolean;
};

export function AssetRow({ assetId, raw, fiat, change, loading, error, onPress, right, subtitle, hideNetwork }: Props) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const currency = useSettings((s) => s.currency);
  const hidden = useSettings((s) => s.hideBalances);
  const asset = getAsset(assetId)!;
  const amount = raw === null || raw === undefined ? '—' : hidden ? '••••' : formatCrypto(raw, assetId, locale);
  const value = fiat === null || fiat === undefined ? '—' : hidden ? '••••' : formatFiat(fiat, currency, locale);
  const up = (change ?? 0) >= 0;

  const content = (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3) }}>
      <AssetIcon assetId={assetId} size={38} badge={!hideNetwork} />
      <View style={{ flex: 1, gap: 3 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(1.5) }}>
          <Txt weight="600" numberOfLines={1}>
            {asset.symbol}
          </Txt>
          {hideNetwork ? null : <NetworkChip text={networkLabel(asset)} />}
        </View>
        <Txt variant="caption" color="textMuted" numberOfLines={1}>
          {subtitle ?? amount}
        </Txt>
      </View>
      {right ?? (
        <View style={{ alignItems: 'flex-end', gap: 3 }}>
          {loading ? (
            <>
              <Skeleton width={72} height={15} />
              <Skeleton width={44} height={11} />
            </>
          ) : (
            <>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 4 }}>
                {error ? <Ionicons name="cloud-offline-outline" size={13} color={colors.warning} accessibilityLabel={t('home.offlineShort')} /> : null}
                <Txt weight="600">{value}</Txt>
              </View>
              {change !== null && change !== undefined ? (
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 2 }}>
                  <Ionicons name={up ? 'caret-up' : 'caret-down'} size={10} color={up ? colors.success : colors.danger} />
                  <Txt variant="caption" weight="500" color={up ? 'success' : 'danger'}>
                    {formatPercent(Math.abs(change), locale).replace(/^[+−-]/, '')}
                  </Txt>
                </View>
              ) : null}
            </>
          )}
        </View>
      )}
    </View>
  );

  if (!onPress) return content;
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={`${asset.symbol} ${asset.network} ${amount} ${value}`}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => ({ opacity: pressed ? 0.6 : 1 })}
    >
      {content}
    </Pressable>
  );
}

export function Divider() {
  const { colors } = useTheme();
  return <View style={{ height: 1, backgroundColor: colors.border, marginStart: 50 }} />;
}
