import { View } from 'react-native';
import { Redirect, router, useLocalSearchParams } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { getAsset, type AssetId } from '@/config';
import { useBalances } from '@/services/balances';
import { fiatValue, formatCrypto, formatFiat, formatPercent, priceOf } from '@/services/fx';
import { isSpam, useHistory } from '@/services/history';
import { usePrices } from '@/services/prices';
import { useSettings } from '@/store/settings';
import { AssetIcon, Banner, Button, Card, Screen, Skeleton, Txt } from '@/ui/components';
import { space } from '@/ui/theme';
import { TxGroups } from '@/ui/TxList';
import { useLocale } from '@/ui/useLocale';

export default function AssetScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const asset = getAsset(id ?? '');
  const { t } = useTranslation();
  const locale = useLocale();
  const currency = useSettings((s) => s.currency);
  const hidden = useSettings((s) => s.hideBalances);
  const showHidden = useSettings((s) => s.showHiddenTx);
  const { byId, refetch, refreshing } = useBalances();
  const prices = usePrices();
  const history = useHistory(asset?.id as AssetId | undefined);

  if (!asset) return <Redirect href="/(tabs)" />;
  const b = byId(asset.id);
  const price = priceOf(asset.id, prices.data, currency);
  const fiat = b.raw !== null ? fiatValue(asset.id, b.raw, prices.data, currency) : null;
  const change = prices.data?.change24h[asset.coingeckoId];
  const items = showHidden ? history.items : history.items.filter((tx) => !isSpam(tx));

  return (
    <Screen back title={`${asset.symbol} · ${asset.network}`} refreshing={refreshing} onRefresh={() => Promise.all([refetch(), history.refetch()])}>
      <View style={{ alignItems: 'center', gap: space(2), paddingVertical: space(5) }}>
        <AssetIcon assetId={asset.id} size={56} />
        {b.loading ? (
          <Skeleton width={180} height={36} />
        ) : (
          <Txt variant="h1" align="center">
            {b.raw === null ? '—' : hidden ? '••••' : formatCrypto(b.raw, asset.id, locale)}
          </Txt>
        )}
        <Txt color="textMuted">{fiat !== null && !hidden ? formatFiat(fiat, currency, locale) : ' '}</Txt>
      </View>
      {b.error ? <Banner kind="warning" text={t('home.offline')} style={{ marginBottom: space(3) }} /> : null}
      <Card style={{ flexDirection: 'row', justifyContent: 'space-between', marginBottom: space(4) }}>
        <Txt color="textMuted">{t('asset.price')}</Txt>
        <Txt weight="600">
          {price !== null ? formatFiat(price, currency, locale) : '—'}
          {change !== undefined ? <Txt color={change >= 0 ? 'success' : 'danger'}>{`  ${formatPercent(change, locale)}`}</Txt> : null}
        </Txt>
      </Card>
      <View style={{ flexDirection: 'row', gap: space(3), marginBottom: space(4) }}>
        <Button
          title={asset.canSend ? t('home.send') : t('common.soon')}
          icon="arrow-up"
          disabled={!asset.canSend}
          onPress={() => router.push({ pathname: '/send/[id]', params: { id: asset.id } })}
          style={{ flex: 1 }}
        />
        <Button title={t('home.receive')} icon="arrow-down" variant="secondary" onPress={() => router.push({ pathname: '/receive/[id]', params: { id: asset.id } })} style={{ flex: 1 }} />
      </View>
      <Txt variant="caption" color="textMuted">
        {t('asset.estimateNote')}
      </Txt>
      <Txt variant="h2" style={{ marginTop: space(5) }}>
        {t('history.title')}
      </Txt>
      {history.errorAssets.length ? <Banner kind="warning" text={t('history.loadError')} style={{ marginTop: space(3) }} /> : null}
      <TxGroups items={items} emptyText={history.loading ? t('common.loading') : t('history.empty')} />
    </Screen>
  );
}
