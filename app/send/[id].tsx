import { useCallback, useEffect, useMemo, useState } from 'react';
import { Pressable, ScrollView, View } from 'react-native';
import { Redirect, router, useFocusEffect, useLocalSearchParams } from 'expo-router';
import * as Clipboard from 'expo-clipboard';
import { useTranslation } from 'react-i18next';
import { getAsset, networksOf, type AssetId } from '@/config';
import { fromBaseUnits, maxSendable, sanitizeAmountInput, toBaseUnits } from '@/core/amount';
import { checkAddress } from '@/core/validate';
import { useSendChecks } from '@/services/sendChecks';
import { formatCrypto, formatFiat, priceOf } from '@/services/fx';
import { usePrices } from '@/services/prices';
import { findContact, useContacts } from '@/store/contacts';
import { parseScanned, useSend } from '@/store/send';
import { useSettings } from '@/store/settings';
import { Banner, Button, Field, IconButton, Screen, Segmented, Txt } from '@/ui/components';
import { networkLabel } from '@/ui/components/AssetRow';
import { ContactAvatar } from '@/ui/ContactAvatar';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { useLocale } from '@/ui/useLocale';

export default function SendForm() {
  const { id, to, amount, fromQr } = useLocalSearchParams<{ id: string; to?: string; amount?: string; fromQr?: string }>();
  const asset = getAsset(id ?? '');
  if (!asset || !asset.canSend) return <Redirect href="/send" />;
  return <SendFormInner assetId={asset.id} initialTo={to} initialAmount={amount} fromQr={fromQr === '1'} />;
}

function SendFormInner({ assetId, initialTo, initialAmount, fromQr }: { assetId: AssetId; initialTo?: string; initialAmount?: string; fromQr?: boolean }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const currency = useSettings((s) => s.currency);
  const prices = usePrices();
  const draft = useSend((s) => s.draft);
  const setDraft = useSend((s) => s.setDraft);
  const [to, setTo] = useState(initialTo || (draft?.assetId === assetId ? draft.to : ''));
  const [amountText, setAmountText] = useState(initialAmount || (draft?.assetId === assetId ? draft.amount : ''));
  const [fiatMode, setFiatMode] = useState(false);
  const [touched, setTouched] = useState(false);

  const asset = getAsset(assetId)!;
  const contacts = useContacts((c) => c.contacts);
  const chainContacts = contacts.filter((c) => c.chain === asset.chain);
  const networks = networksOf(asset.symbol);
  const addrCheck = checkAddress(asset.chain, to);
  const validTo = addrCheck.ok ? addrCheck.address : null;
  const matchedContact = validTo ? findContact(contacts, asset.chain, validTo) : undefined;
  const price = priceOf(assetId, prices.data, currency);

  const coinText = useMemo(() => {
    if (!fiatMode) return amountText;
    const v = Number(amountText.replace(',', '.'));
    if (!price || !Number.isFinite(v) || v <= 0) return '';
    return (v / price).toFixed(Math.min(asset.decimals, 8)).replace(/\.?0+$/, '');
  }, [amountText, fiatMode, price, asset.decimals]);

  const amount = useMemo(() => {
    try {
      return coinText ? toBaseUnits(coinText, asset.decimals) : null;
    } catch {
      return null;
    }
  }, [coinText, asset.decimals]);

  const { balance, feeBalance, fee, feeAssetId, feeInSame } = useSendChecks(assetId, validTo, amount);

  useFocusEffect(
    useCallback(() => {
      const scanned = useSend.getState().scanned;
      if (scanned && scanned.assetId === assetId) {
        setTo(parseScanned(scanned.value));
        useSend.getState().setScanned(null);
      }
    }, [assetId]),
  );

  useEffect(() => setTouched(false), [assetId]);

  const addressError =
    !to || addrCheck.ok ? null : addrCheck.error === 'checksum' ? t('send.errors.addressChecksum') : addrCheck.error === 'network' ? t('send.errors.addressNetwork', { network: asset.network }) : t('send.errors.addressFormat');

  const feeValue = fee.data?.fee ?? null;
  const feeAsset = getAsset(feeAssetId)!;
  let amountError: string | null = null;
  if (amountText && amount === null) amountError = t('send.errors.amountFormat');
  else if (amount !== null && amount <= 0n) amountError = t('send.errors.amountZero');
  else if (amount !== null && balance !== null && amount > balance) amountError = t('send.errors.insufficientFunds');
  else if (amount !== null && feeValue !== null && balance !== null && feeInSame && amount + feeValue > balance) amountError = t('send.errors.insufficientWithFee');
  else if (amount !== null && feeValue !== null && !feeInSame && feeBalance !== null && feeBalance < feeValue) {
    amountError = t('send.errors.needFeeCoin', { amount: formatCrypto(feeValue - feeBalance, feeAsset.id, locale, false), symbol: feeAsset.symbol });
  }

  const setMax = () => {
    if (balance === null) return;
    const max = maxSendable(balance, feeInSame ? (feeValue ?? 0n) : 0n, feeInSame);
    setFiatMode(false);
    setAmountText(fromBaseUnits(max, asset.decimals));
    setTouched(true);
  };

  const equivalent = (() => {
    if (!amount || !price) return ' ';
    if (fiatMode) return `≈ ${formatCrypto(amount, assetId, locale)}`;
    return `≈ ${formatFiat(Number(fromBaseUnits(amount, asset.decimals)) * price, currency, locale)}`;
  })();

  const canContinue = !!validTo && amount !== null && amount > 0n && !amountError && balance !== null && (!!fee.data || fee.isError);

  const proceed = () => {
    if (!canContinue || !validTo || !amount) {
      haptics.error();
      setTouched(true);
      return;
    }
    setDraft({ assetId, to: validTo, amount: fromBaseUnits(amount, asset.decimals) });
    router.push('/send/confirm');
  };

  return (
    <Screen back title={t('send.title', { symbol: asset.symbol })} footer={<Button title={t('common.continue')} disabled={!canContinue} onPress={proceed} />}>
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        {fromQr ? <Banner kind="info" text={t('pay.fromQr')} /> : null}
        <Field
          label={t('send.recipient')}
          value={to}
          onChangeText={(v) => setTo(v.trim())}
          placeholder={asset.chain === 'eth' ? '0x…' : 'T…'}
          autoCapitalize="none"
          autoCorrect={false}
          spellCheck={false}
          mono
          multiline
          error={addressError}
          hint={matchedContact ? `${t('send.contactMatch', { name: matchedContact.name })} · ${asset.network}` : t('send.network', { network: asset.network })}
          right={
            <View style={{ flexDirection: 'row' }}>
              <IconButton
                name="clipboard-outline"
                label={t('send.paste')}
                onPress={async () => {
                  const v = await Clipboard.getStringAsync();
                  if (v) setTo(parseScanned(v));
                }}
              />
              <IconButton name="qr-code-outline" label={t('send.scan')} onPress={() => router.push({ pathname: '/scan', params: { assetId } })} />
            </View>
          }
        />
        {chainContacts.length ? (
          <View style={{ gap: space(2), marginTop: -space(2) }}>
            <Txt variant="caption" color="textMuted">
              {t('contacts.title')}
            </Txt>
            <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: space(2) }}>
              {chainContacts.map((c) => (
                <Pressable
                  key={c.id}
                  accessibilityRole="button"
                  accessibilityLabel={c.name}
                  onPress={() => {
                    haptics.tap();
                    setTo(c.address);
                  }}
                  style={{ flexDirection: 'row', alignItems: 'center', gap: space(2), paddingVertical: 5, paddingStart: 5, paddingEnd: space(3), borderRadius: radius.pill, backgroundColor: matchedContact?.id === c.id ? colors.surface3 : colors.surface2, borderWidth: 1, borderColor: matchedContact?.id === c.id ? colors.borderStrong : colors.border }}
                >
                  <ContactAvatar name={c.name} size={26} />
                  <Txt variant="caption" weight="600">
                    {c.name}
                  </Txt>
                </Pressable>
              ))}
            </ScrollView>
          </View>
        ) : null}
        {networks.length > 1 ? (
          <View style={{ gap: space(2) }}>
            <Txt variant="caption" color="textMuted">
              {t('send.networkSelect')}
            </Txt>
            <Segmented options={networks.map((n) => ({ value: n.id, label: `${networkLabel(n)} · ${n.chain === 'tron' ? 'TRON' : 'Ethereum'}` }))} value={assetId} onChange={(v) => router.setParams({ id: v })} />
          </View>
        ) : null}
        <View style={{ gap: space(2) }}>
          <Field
            label={t('send.amount')}
            value={amountText}
            onChangeText={(v) => {
              setTouched(true);
              setAmountText(sanitizeAmountInput(v, fiatMode ? 2 : asset.decimals));
            }}
            keyboardType="decimal-pad"
            placeholder="0"
            error={touched ? amountError : null}
            style={{ fontSize: 22, fontFamily: 'Inter_600SemiBold' }}
            right={
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
                <Pressable
                  accessibilityRole="button"
                  accessibilityLabel={t('send.toggleCurrency')}
                  disabled={!price}
                  onPress={() => {
                    haptics.tap();
                    setAmountText('');
                    setFiatMode((m) => !m);
                  }}
                  style={{ paddingHorizontal: space(2), paddingVertical: space(1.5), borderRadius: radius.sm, backgroundColor: colors.surface, opacity: price ? 1 : 0.4 }}
                >
                  <Txt variant="caption" weight="700">
                    {fiatMode ? currency : asset.symbol} ⇅
                  </Txt>
                </Pressable>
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
              </View>
            }
          />
          <Txt color="textMuted">{equivalent}</Txt>
        </View>
        <View style={{ gap: space(1) }}>
          <Txt variant="caption" color="textMuted">
            {t('send.available')}: {balance !== null ? formatCrypto(balance, assetId, locale) : '—'}
          </Txt>
          <Txt variant="caption" color="textMuted">
            {t('send.feeEstimate')}: {feeValue !== null ? `≈ ${formatCrypto(feeValue, feeAsset.id, locale)}` : fee.isError ? t('send.feeUnavailable') : '…'}
          </Txt>
        </View>
      </View>
    </Screen>
  );
}
