import { useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { useQuery } from '@tanstack/react-query';
import { useTranslation } from 'react-i18next';
import { listAssets, FIATS, RAMP, getAsset, type AssetId, type Fiat } from '@/config';
import { sanitizeAmountInput, toBaseUnits } from '@/core/amount';
import { useBalances } from '@/services/balances';
import { RampQuoteError, formatCardInput, luhnValid, getRampProvider, type RampProvider, type SellQuote } from '@/services/demoRamp';
import { formatCrypto, formatFiat, formatNumber } from '@/services/fx';
import { usePrices } from '@/services/prices';
import { isDemo } from '@/env/mode';
import { NotConfigured } from '@/ui/NotConfigured';
import { useSettings } from '@/store/settings';
import { useAuthorize } from '@/ui/AuthProvider';
import { AssetIcon, Button, Card, Field, Screen, Segmented, Txt, useToast } from '@/ui/components';
import { DemoBadge, DemoSuccess, QuoteRow } from '@/ui/Demo';
import { radius, space, useTheme } from '@/ui/theme';
import { useCountdown } from '@/ui/useCountdown';
import { useLocale } from '@/ui/useLocale';


export default function Sell() {
  const { t } = useTranslation();
  const provider = getRampProvider();
  if (!provider) return <NotConfigured integration="offRamp" title={t('sell.title')} />;
  return <SellInner rampProvider={provider} />;
}

function SellInner({ rampProvider }: { rampProvider: RampProvider }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const authorize = useAuthorize();
  const toast = useToast();
  const prices = usePrices();
  const { byId } = useBalances();
  const defaultFiat = useSettings((s) => s.currency);
  const [assetId, setAssetId] = useState<AssetId>('usdt-nile');
  const [fiat, setFiat] = useState<Fiat>(defaultFiat === 'USD' ? 'KZT' : defaultFiat);
  const [amountText, setAmountText] = useState('');
  const [card, setCard] = useState('');
  const [processing, setProcessing] = useState(false);
  const [doneId, setDoneId] = useState<string | null>(null);
  const [summary, setSummary] = useState('');
  const asset = getAsset(assetId)!;
  const cryptoAmount = Number(amountText.replace(',', '.')) || 0;
  const balance = byId(assetId).raw;

  useEffect(() => () => setCard(''), []);

  const quote = useQuery({
    queryKey: ['sell-quote', assetId, fiat, cryptoAmount, prices.data?.updatedAt],
    enabled: cryptoAmount > 0 && !!prices.data,
    queryFn: () => rampProvider.getQuote({ kind: 'sell', assetId, fiat, cryptoAmount }, prices.data) as Promise<SellQuote>,
    refetchInterval: RAMP.quoteTtlSec * 1000,
    retry: false,
  });
  const left = useCountdown(quote.data?.expiresAt ?? null);
  useEffect(() => {
    if (quote.data && left === 0) quote.refetch();
  }, [left]);

  const limits = rampProvider.limits(fiat, prices.data);
  const quoteError = quote.error instanceof RampQuoteError ? quote.error.code : null;
  const amountError =
    quoteError === 'BELOW_MIN' && limits
      ? t('buy.min', { amount: formatFiat(limits.min, fiat, locale) })
      : quoteError === 'ABOVE_MAX' && limits
        ? t('buy.max', { amount: formatFiat(limits.max, fiat, locale) })
        : null;
  const units = (() => {
    try {
      return amountText ? toBaseUnits(amountText.replace(',', '.'), asset.decimals) : null;
    } catch {
      return null;
    }
  })();
  const overBalance = rampProvider.id === 'demo-ledger' && units !== null && balance !== null && units > balance;
  const shownAmountError = overBalance ? t('send.errors.insufficientFunds') : amountError;
  const digits = card.replace(/\D/g, '');
  const cardError = digits.length >= 13 && !luhnValid(digits) ? t('sell.cardInvalid') : null;
  const cardOk = luhnValid(digits);

  const submit = async () => {
    if (!quote.data || !cardOk || overBalance) return;
    const ok = await authorize({ reason: t('sell.authReason'), allowBiometrics: false });
    if (!ok) return;
    setProcessing(true);
    const last4 = digits.slice(-4);
    setCard('');
    let res;
    try {
      res = await rampProvider.startSale(quote.data, { cardLast4: last4 });
    } catch {
      setProcessing(false);
      toast(t('send.errors.insufficientFunds'));
      return;
    }
    setSummary(`${formatNumber(quote.data.cryptoAmount, locale, 8)} ${asset.symbol} → ≈ ${formatFiat(quote.data.fiatAmount, fiat, locale)} · •••• ${last4}`);
    setProcessing(false);
    setDoneId(res.id);
  };

  if (doneId) return <DemoSuccess title={t('sell.successTitle')} summary={summary} id={doneId} note={isDemo() ? t('demo.debitedNote') : undefined} onDone={() => router.replace('/(tabs)')} />;

  return (
    <Screen back title={t('sell.title')} footer={<Button title={t('sell.sell')} disabled={!quote.data || !cardOk || overBalance || processing} loading={processing} onPress={submit} />}>
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        <Segmented
          options={[
            { value: 'buy', label: t('home.buy') },
            { value: 'sell', label: t('home.sell') },
          ]}
          value={'sell'}
          onChange={(v) => v !== 'sell' && router.replace('/buy')}
        />
        <DemoBadge text={t('demo.paymentNotProcessed')} />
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
                style={{ flexDirection: 'row', alignItems: 'center', gap: space(2), paddingVertical: space(2), paddingHorizontal: space(3), borderRadius: radius.pill, backgroundColor: active ? colors.accent : colors.surface2 }}
              >
                <AssetIcon assetId={id} size={22} />
                <Txt weight="600" style={{ color: active ? colors.accentText : colors.text }}>
                  {a.standard ? `${a.symbol} ${a.standard}` : a.symbol}
                </Txt>
              </Pressable>
            );
          })}
        </View>
        <Field
          label={t('sell.youSell')}
          value={amountText}
          onChangeText={(v) => setAmountText(sanitizeAmountInput(v, Math.min(asset.decimals, 8)))}
          keyboardType="decimal-pad"
          placeholder="0"
          style={{ fontSize: 22, fontFamily: 'Inter_600SemiBold' }}
          right={<Txt weight="700">{asset.symbol}</Txt>}
          error={shownAmountError}
          hint={`${t('send.available')}: ${balance !== null ? formatCrypto(balance, assetId, locale) : '—'}`}
        />
        <View style={{ gap: space(2) }}>
          <Txt variant="caption" color="textMuted">
            {t('sell.receiveIn')}
          </Txt>
          <Segmented options={FIATS.map((f) => ({ value: f, label: f }))} value={fiat} onChange={setFiat} />
        </View>
        <Card style={{ gap: space(3) }}>
          {quote.isFetching && !quote.data ? (
            <ActivityIndicator color={colors.highlight} />
          ) : quote.data ? (
            <>
              <Txt variant="h2">{t('sell.youGet', { amount: formatFiat(quote.data.fiatAmount, fiat, locale) })}</Txt>
              <QuoteRow label={t('buy.rate')} value={`1 ${asset.symbol} = ${formatFiat(quote.data.rate, fiat, locale)}`} />
              <QuoteRow label={t('buy.providerFee', { pct: formatNumber(RAMP.providerFeePct, locale) })} value={formatFiat(quote.data.providerFee, fiat, locale)} />
              <QuoteRow label={t('buy.networkFee')} value={formatFiat(quote.data.networkFee, fiat, locale)} />
              <Txt variant="caption" color="textMuted">
                {t('buy.refreshIn', { sec: left })}
              </Txt>
            </>
          ) : (
            <Txt color="textMuted">{t('sell.enterAmount')}</Txt>
          )}
        </Card>
        <Field
          label={t('sell.card')}
          value={card}
          onChangeText={(v) => setCard(formatCardInput(v))}
          keyboardType="number-pad"
          placeholder="0000 0000 0000 0000"
          autoComplete="off"
          autoCorrect={false}
          textContentType="none"
          importantForAutofill="no"
          mono
          error={cardError}
          hint={t('sell.cardHint')}
        />
      </View>
    </Screen>
  );
}
