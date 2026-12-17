import { useMemo, useState } from 'react';
import { Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { listAssets, getAsset, type AssetId } from '@/config';
import { fromBaseUnits, sanitizeAmountInput, toBaseUnits } from '@/core/amount';
import { addressFor } from '@/core/chains';
import { isDemo } from '@/env/mode';
import { NotConfigured } from '@/ui/NotConfigured';
import { ledgerSwap } from '@/demo/ledger';
import { useBalances } from '@/services/balances';
import { formatCrypto, formatNumber } from '@/services/fx';
import { usePrices } from '@/services/prices';
import { SWAP_FEE_BPS, quoteSwap } from '@/services/swap';
import { useNotifications } from '@/store/notifications';
import { useWallet } from '@/store/wallet';
import { useAuthorize } from '@/ui/AuthProvider';
import { AssetIcon, Button, Card, Field, IconButton, Screen, Txt, useToast } from '@/ui/components';
import { DemoBadge, DemoSuccess, QuoteRow } from '@/ui/Demo';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { useLocale } from '@/ui/useLocale';

function AssetChips({ value, onChange }: { value: AssetId; onChange: (id: AssetId) => void }) {
  const { colors } = useTheme();
  return (
    <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: space(2) }}>
      {listAssets().map((a) => {
        const active = a.id === value;
        return (
          <Pressable
            key={a.id}
            accessibilityRole="button"
            accessibilityState={{ selected: active }}
            accessibilityLabel={`${a.symbol} ${a.network}`}
            onPress={() => onChange(a.id)}
            style={{ flexDirection: 'row', alignItems: 'center', gap: space(2), paddingVertical: space(2), paddingHorizontal: space(3), borderRadius: radius.pill, backgroundColor: active ? colors.accent : colors.surface2 }}
          >
            <AssetIcon assetId={a.id} size={22} />
            <Txt weight="600" style={{ color: active ? colors.accentText : colors.text }}>
              {a.standard ? `${a.symbol} ${a.standard}` : a.symbol}
            </Txt>
          </Pressable>
        );
      })}
    </View>
  );
}

export default function Swap() {
  const { t } = useTranslation();
  if (!isDemo()) return <NotConfigured integration="swap" title={t('swap.title')} />;
  return <SwapInner />;
}

function SwapInner() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const toast = useToast();
  const authorize = useAuthorize();
  const prices = usePrices();
  const { byId } = useBalances();
  const addresses = useWallet((s) => s.addresses);
  const [from, setFrom] = useState<AssetId>('usdt-nile');
  const [to, setTo] = useState<AssetId>('eth-sepolia');
  const [amountText, setAmountText] = useState('');
  const [busy, setBusy] = useState(false);
  const [done, setDone] = useState<{ id: string; summary: string } | null>(null);

  const fromAsset = getAsset(from)!;
  const toAsset = getAsset(to)!;
  const balance = byId(from).raw;

  const give = useMemo(() => {
    try {
      return amountText ? toBaseUnits(amountText.replace(',', '.'), fromAsset.decimals) : null;
    } catch {
      return null;
    }
  }, [amountText, fromAsset.decimals]);

  const quote = give !== null ? quoteSwap(from, to, give, prices.data ?? null) : null;
  const ok = quote !== null && typeof quote !== 'string' ? quote : null;
  const overBalance = give !== null && balance !== null && give > balance;

  let error: string | null = null;
  if (overBalance) error = t('send.errors.insufficientFunds');
  else if (quote === 'NO_PRICE') error = t('home.noPrices');
  else if (quote === 'TOO_SMALL') error = t('swap.tooSmall');
  else if (amountText && give === null) error = t('send.errors.amountFormat');

  const pickFrom = (id: AssetId) => {
    if (id === to) setTo(from);
    setFrom(id);
    setAmountText('');
  };

  const pickTo = (id: AssetId) => {
    if (id === from) setFrom(to);
    setTo(id);
  };

  const flip = () => {
    haptics.tap();
    setFrom(to);
    setTo(from);
    setAmountText('');
  };

  const setMax = () => {
    if (balance === null) return;
    setAmountText(fromBaseUnits(balance, fromAsset.decimals));
  };

  const submit = async () => {
    if (!ok || overBalance || !addresses) return;
    const allowed = await authorize({ reason: t('swap.authReason') });
    if (!allowed) return;
    setBusy(true);
    try {
      const id = await ledgerSwap(
        { assetId: from, address: addressFor(from, addresses), amount: ok.give },
        { assetId: to, address: addressFor(to, addresses), amount: ok.receive },
      );
      haptics.success();
      const notes = useNotifications.getState();
      if (notes.enabled) notes.add({ id: `swap:${id}`, kind: 'swap', assetId: from, raw: ok.give.toString(), toAssetId: to, toRaw: ok.receive.toString() });
      setDone({ id: id.slice(0, 18), summary: `${formatCrypto(ok.give, from, locale)} → ${formatCrypto(ok.receive, to, locale)}` });
    } catch {
      haptics.error();
      toast(t('send.errors.insufficientFunds'));
    } finally {
      setBusy(false);
    }
  };

  if (done) return <DemoSuccess title={t('swap.successTitle')} summary={done.summary} id={done.id} note={t('demo.swapNote')} onDone={() => router.replace('/(tabs)')} />;

  return (
    <Screen back title={t('swap.title')} footer={<Button title={t('swap.submit')} disabled={!ok || !!error || busy} loading={busy} onPress={submit} />}>
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        <DemoBadge text={t('demo.swapBadge')} />
        <View style={{ gap: space(3) }}>
          <Txt variant="caption" color="textMuted">
            {t('swap.from')}
          </Txt>
          <AssetChips value={from} onChange={pickFrom} />
          <Field
            label={t('swap.amount')}
            value={amountText}
            onChangeText={(v) => setAmountText(sanitizeAmountInput(v, Math.min(fromAsset.decimals, 8)))}
            keyboardType="decimal-pad"
            placeholder="0"
            style={{ fontSize: 22, fontFamily: 'Inter_600SemiBold' }}
            error={error}
            hint={`${t('send.available')}: ${balance !== null ? formatCrypto(balance, from, locale) : '—'}`}
            right={
              <Pressable
                accessibilityRole="button"
                accessibilityLabel={t('send.max')}
                onPress={setMax}
                style={{ paddingHorizontal: space(2), paddingVertical: space(1.5), borderRadius: radius.sm, backgroundColor: colors.accent }}
              >
                <Txt variant="caption" weight="700" style={{ color: colors.accentText }}>
                  {t('send.max')}
                </Txt>
              </Pressable>
            }
          />
        </View>
        <View style={{ alignItems: 'center' }}>
          <IconButton name="swap-vertical" label={t('swap.flip')} onPress={flip} />
        </View>
        <View style={{ gap: space(3) }}>
          <Txt variant="caption" color="textMuted">
            {t('swap.to')}
          </Txt>
          <AssetChips value={to} onChange={pickTo} />
        </View>
        <Card style={{ gap: space(3) }}>
          <Txt variant="caption" color="textMuted">
            {t('swap.youGet')}
          </Txt>
          <Txt variant="h2">{ok ? `≈ ${formatCrypto(ok.receive, to, locale)}` : `— ${toAsset.symbol}`}</Txt>
          {ok ? (
            <>
              <QuoteRow label={t('swap.rate')} value={`1 ${fromAsset.symbol} = ${formatNumber(ok.rate, locale, 8)} ${toAsset.symbol}`} />
              <QuoteRow label={t('swap.fee', { pct: formatNumber(Number(SWAP_FEE_BPS) / 100, locale) })} value={formatCrypto(ok.fee, from, locale)} />
            </>
          ) : null}
        </Card>
      </View>
    </Screen>
  );
}
