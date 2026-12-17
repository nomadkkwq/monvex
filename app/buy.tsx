import { useEffect, useState } from 'react';
import { ActivityIndicator, Platform, Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useQuery } from '@tanstack/react-query';
import { useTranslation } from 'react-i18next';
import { listAssets, FIATS, RAMP, getAsset, type AssetId, type Fiat } from '@/config';
import { sanitizeAmountInput } from '@/core/amount';
import { formatFiat, formatNumber } from '@/services/fx';
import { RampQuoteError, getRampProvider, type RampProvider, type BuyQuote, type PaymentMethod } from '@/services/demoRamp';
import { usePrices } from '@/services/prices';
import { isDemo } from '@/env/mode';
import { NotConfigured } from '@/ui/NotConfigured';
import { useSettings } from '@/store/settings';
import { useAuthorize } from '@/ui/AuthProvider';
import { AssetIcon, Banner, Button, Card, Field, Screen, Segmented, Sheet, Txt } from '@/ui/components';
import { DemoBadge, DemoSuccess, QuoteRow } from '@/ui/Demo';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { useCountdown } from '@/ui/useCountdown';
import { useLocale } from '@/ui/useLocale';


function PaymentOption({ method, selected, onPress }: { method: PaymentMethod; selected: boolean; onPress: () => void }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const icon = method === 'card' ? 'card-outline' : 'wallet-outline';
  const label = method === 'apple_pay' ? 'Apple Pay' : method === 'google_pay' ? 'Google Pay' : t('buy.card');
  return (
    <Pressable
      accessibilityRole="radio"
      accessibilityState={{ checked: selected }}
      accessibilityLabel={label}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={{
        flexDirection: 'row',
        alignItems: 'center',
        gap: space(3),
        padding: space(4),
        borderRadius: radius.md,
        backgroundColor: colors.surface,
        borderWidth: 2,
        borderColor: selected ? colors.accent : 'transparent',
      }}
    >
      <Ionicons name={icon} size={22} color={colors.text} />
      <Txt weight="600" style={{ flex: 1 }}>
        {label}
      </Txt>
      <Ionicons name={selected ? 'radio-button-on' : 'radio-button-off'} size={22} color={selected ? colors.accent : colors.textMuted} />
    </Pressable>
  );
}

export default function Buy() {
  const { t } = useTranslation();
  const provider = getRampProvider();
  if (!provider) return <NotConfigured integration="onRamp" title={t('buy.title')} />;
  return <BuyInner rampProvider={provider} />;
}

function BuyInner({ rampProvider }: { rampProvider: RampProvider }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const authorize = useAuthorize();
  const prices = usePrices();
  const defaultFiat = useSettings((s) => s.currency);
  const [assetId, setAssetId] = useState<AssetId>('usdt-nile');
  const [fiat, setFiat] = useState<Fiat>(defaultFiat);
  const [amountText, setAmountText] = useState('');
  const nativeMethod: PaymentMethod = Platform.OS === 'ios' ? 'apple_pay' : 'google_pay';
  const [method, setMethod] = useState<PaymentMethod>(nativeMethod);
  const [sheet, setSheet] = useState(false);
  const [processing, setProcessing] = useState(false);
  const [doneId, setDoneId] = useState<string | null>(null);
  const asset = getAsset(assetId)!;
  const fiatAmount = Number(amountText.replace(',', '.')) || 0;
  const limits = rampProvider.limits(fiat, prices.data);

  const quote = useQuery({
    queryKey: ['buy-quote', assetId, fiat, fiatAmount, prices.data?.updatedAt],
    enabled: fiatAmount > 0 && !!prices.data,
    queryFn: () => rampProvider.getQuote({ kind: 'buy', assetId, fiat, fiatAmount }, prices.data) as Promise<BuyQuote>,
    refetchInterval: RAMP.quoteTtlSec * 1000,
    retry: false,
  });
  const left = useCountdown(quote.data?.expiresAt ?? null);

  useEffect(() => {
    if (quote.data && left === 0) quote.refetch();
  }, [left]);

  const quoteError = quote.error instanceof RampQuoteError ? quote.error.code : null;
  const errorText =
    quoteError === 'BELOW_MIN' && limits
      ? t('buy.min', { amount: formatFiat(limits.min, fiat, locale) })
      : quoteError === 'ABOVE_MAX' && limits
        ? t('buy.max', { amount: formatFiat(limits.max, fiat, locale) })
        : quoteError === 'NO_PRICE'
          ? t('home.noPrices')
          : null;

  const pay = async () => {
    if (!quote.data) return;
    setSheet(false);
    const ok = await authorize({ reason: t('buy.authReason') });
    if (!ok) return;
    setProcessing(true);
    const res = await rampProvider.startPurchase(quote.data, method);
    setProcessing(false);
    haptics.success();
    setDoneId(res.id);
  };

  if (doneId && quote.data) {
    return (
      <DemoSuccess
        title={t('buy.successTitle')}
        summary={`${formatFiat(quote.data.fiatAmount, fiat, locale)} → ≈ ${formatNumber(quote.data.cryptoAmount, locale, 8)} ${asset.symbol}`}
        id={doneId}
        note={isDemo() ? t('demo.creditedNote') : undefined}
        onDone={() => router.replace('/(tabs)')}
      />
    );
  }

  return (
    <Screen
      back
      title={t('buy.title')}
      footer={<Button title={t('buy.buy')} disabled={!quote.data || processing} loading={processing} onPress={() => setSheet(true)} />}
    >
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        <Segmented
          options={[
            { value: 'buy', label: t('home.buy') },
            { value: 'sell', label: t('home.sell') },
          ]}
          value={'buy'}
          onChange={(v) => v !== 'buy' && router.replace('/sell')}
        />
        <DemoBadge text={t('demo.paymentNotProcessed')} />
        <View style={{ gap: space(2) }}>
          <Txt variant="caption" color="textMuted">
            {t('buy.asset')}
          </Txt>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: space(2) }}>
            {listAssets().map((x) => x.id).map((id) => {
              const a = getAsset(id)!;
              const active = id === assetId;
              return (
                <Pressable
                  key={id}
                  accessibilityRole="button"
                  accessibilityState={{ selected: active }}
                  accessibilityLabel={`${a.symbol} ${a.network}`}
                  onPress={() => setAssetId(id)}
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: space(2),
                    paddingVertical: space(2),
                    paddingHorizontal: space(3),
                    borderRadius: radius.pill,
                    backgroundColor: active ? colors.accent : colors.surface2,
                  }}
                >
                  <AssetIcon assetId={id} size={22} />
                  <Txt weight="600" style={{ color: active ? colors.accentText : colors.text }}>
                    {a.standard ? `${a.symbol} ${a.standard}` : a.symbol}
                  </Txt>
                </Pressable>
              );
            })}
          </View>
        </View>
        <Segmented options={FIATS.map((f) => ({ value: f, label: f }))} value={fiat} onChange={setFiat} />
        <Field
          label={t('buy.youPay')}
          value={amountText}
          onChangeText={(v) => setAmountText(sanitizeAmountInput(v, 2))}
          keyboardType="decimal-pad"
          placeholder={limits ? formatNumber(limits.min, locale) : '0'}
          style={{ fontSize: 22, fontFamily: 'Inter_600SemiBold' }}
          right={<Txt weight="700">{fiat}</Txt>}
          error={errorText}
          hint={limits ? t('buy.limits', { min: formatFiat(limits.min, fiat, locale), max: formatFiat(limits.max, fiat, locale) }) : null}
        />
        <Card style={{ gap: space(3) }}>
          {quote.isFetching && !quote.data ? (
            <ActivityIndicator color={colors.highlight} />
          ) : quote.data ? (
            <>
              <Txt variant="h2">{t('buy.youGet', { amount: formatNumber(quote.data.cryptoAmount, locale, 8), symbol: asset.symbol })}</Txt>
              <QuoteRow label={t('buy.rate')} value={`1 ${asset.symbol} = ${formatFiat(quote.data.rate, fiat, locale)}`} />
              <QuoteRow label={t('buy.providerFee', { pct: formatNumber(RAMP.providerFeePct, locale) })} value={formatFiat(quote.data.providerFee, fiat, locale)} />
              <QuoteRow label={t('buy.networkFee')} value={formatFiat(quote.data.networkFee, fiat, locale)} />
              <Txt variant="caption" color="textMuted">
                {t('buy.refreshIn', { sec: left })}
              </Txt>
            </>
          ) : (
            <Txt color="textMuted">{t('buy.enterAmount')}</Txt>
          )}
        </Card>
        <View style={{ gap: space(2) }}>
          <Txt variant="caption" color="textMuted">
            {t('buy.method')}
          </Txt>
          <PaymentOption method={nativeMethod} selected={method === nativeMethod} onPress={() => setMethod(nativeMethod)} />
          <PaymentOption method="card" selected={method === 'card'} onPress={() => setMethod('card')} />
        </View>
        <Banner kind="info" text={t('buy.partnerNote')} />
      </View>

      <Sheet visible={sheet} onClose={() => setSheet(false)}>
        {quote.data ? (
          <View style={{ gap: space(4) }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
                <Ionicons name={method === 'card' ? 'card-outline' : 'wallet-outline'} size={22} color={colors.text} />
                <Txt variant="h2">{method === 'apple_pay' ? 'Apple Pay' : method === 'google_pay' ? 'Google Pay' : t('buy.card')}</Txt>
              </View>
              <DemoBadge text={t('demo.short')} compact />
            </View>
            <QuoteRow label={t('buy.payTo')} value={t('buy.demoMerchant')} />
            <QuoteRow label={t('buy.paymentCard')} value={`•••• ${RAMP.demoCardLast4}`} />
            <View style={{ height: 1, backgroundColor: colors.border }} />
            <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
              <Txt weight="700">{t('buy.total')}</Txt>
              <Txt weight="700">{formatFiat(quote.data.fiatAmount, fiat, locale)}</Txt>
            </View>
            <Txt variant="caption" color="warning" align="center">
              {t('demo.paymentNotProcessed')}
            </Txt>
            <Button title={t('buy.confirmPay')} onPress={pay} icon="lock-closed-outline" />
            <Button title={t('common.cancel')} variant="ghost" onPress={() => setSheet(false)} />
          </View>
        ) : null}
      </Sheet>
    </Screen>
  );
}
