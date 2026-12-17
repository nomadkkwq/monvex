import { useMemo, useState } from 'react';
import { View } from 'react-native';
import { Redirect, router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { listAssets, getAsset } from '@/config';
import { fromBaseUnits, toBaseUnits } from '@/core/amount';
import { findLookalike, sameAddress } from '@/core/validate';
import { formatCrypto, formatFiat, priceOf } from '@/services/fx';
import { useHistory } from '@/services/history';
import { usePrices } from '@/services/prices';
import { useSendChecks } from '@/services/sendChecks';
import { useSend, type SendDraft } from '@/store/send';
import { useSettings } from '@/store/settings';
import { useWallet } from '@/store/wallet';
import { useAuthorize } from '@/ui/AuthProvider';
import { Banner, Button, Card, Checkbox, Screen, Skeleton, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { space } from '@/ui/theme';
import { useLocale } from '@/ui/useLocale';

export default function SendConfirm() {
  const draft = useSend((s) => s.draft);
  if (!draft) return <Redirect href="/send" />;
  return <ConfirmInner draft={draft} />;
}

function Row({ label, value, mono, bold }: { label: string; value: string; mono?: boolean; bold?: boolean }) {
  return (
    <View style={{ gap: 2 }}>
      <Txt variant="caption" color="textMuted">
        {label}
      </Txt>
      <Txt variant={mono ? 'mono' : 'body'} weight={bold ? '700' : undefined} selectable={mono} style={mono ? { writingDirection: 'ltr', textAlign: 'left' } : undefined}>
        {value}
      </Txt>
    </View>
  );
}

function ConfirmInner({ draft }: { draft: SendDraft }) {
  const { t } = useTranslation();
  const locale = useLocale();
  const authorize = useAuthorize();
  const currency = useSettings((s) => s.currency);
  const prices = usePrices();
  const recipients = useWallet((s) => s.recipients);
  const history = useHistory();
  const asset = getAsset(draft.assetId)!;
  const amount = toBaseUnits(draft.amount, asset.decimals);
  const { from, balance, feeBalance, fee, feeAssetId, feeInSame } = useSendChecks(draft.assetId, draft.to, amount, true);
  const feeAsset = getAsset(feeAssetId)!;
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);

  const known = useMemo(() => {
    const sameChain = new Set(listAssets().filter((a) => a.chain === asset.chain).map((a) => a.id));
    const fromHistory = history.items.filter((tx) => tx.direction === 'out' && sameChain.has(tx.assetId)).map((tx) => tx.counterparty);
    const saved = recipients.filter((r) => r.chain === asset.chain).map((r) => r.address);
    return [...new Set([...saved, ...fromHistory])].filter(Boolean);
  }, [history.items, recipients, asset.chain]);

  const self = sameAddress(asset.chain, draft.to, from);
  const lookalike = findLookalike(asset.chain, draft.to, known);

  const price = priceOf(asset.id, prices.data, currency);
  const feePrice = priceOf(feeAsset.id, prices.data, currency);
  const amountNum = Number(draft.amount);
  const feeValue = fee.data?.fee ?? null;
  const feeNum = feeValue !== null ? Number(fromBaseUnits(feeValue, feeAsset.decimals)) : null;
  const fiatAmount = price !== null ? amountNum * price : null;
  const fiatFee = feePrice !== null && feeNum !== null ? feeNum * feePrice : null;

  let blockError: string | null = null;
  if (balance !== null && amount > balance) blockError = t('send.errors.insufficientFunds');
  else if (feeValue !== null && feeInSame && balance !== null && amount + feeValue > balance) blockError = t('send.errors.insufficientWithFee');
  else if (feeValue !== null && !feeInSame && feeBalance !== null && feeBalance < feeValue)
    blockError = t('send.errors.needFeeCoin', { amount: formatCrypto(feeValue - feeBalance, feeAsset.id, locale, false), symbol: feeAsset.symbol });

  const total = feeInSame && feeValue !== null ? formatCrypto(amount + feeValue, asset.id, locale) : `${formatCrypto(amount, asset.id, locale)} + ${feeValue !== null ? formatCrypto(feeValue, feeAsset.id, locale) : '…'}`;

  const canConfirm = !!fee.data && !blockError && (!lookalike || checked) && !busy;

  const confirm = async () => {
    if (!fee.data) return;
    setBusy(true);
    const ok = await authorize({ reason: t('send.authReason', { amount: formatCrypto(amount, asset.id, locale) }) });
    setBusy(false);
    if (!ok) {
      haptics.error();
      return;
    }
    useSend.getState().setIntent({ ...draft, fee: fee.data, authorizedAt: Date.now() });
    router.replace('/send/result');
  };

  return (
    <Screen back title={t('confirm.title')} footer={<Button title={t('confirm.confirm')} disabled={!canConfirm} loading={busy} onPress={confirm} />}>
      <View style={{ gap: space(4), paddingTop: space(2) }}>
        <View style={{ alignItems: 'center', gap: space(1), paddingVertical: space(3) }}>
          <Txt variant="h1" align="center">
            {formatCrypto(amount, asset.id, locale)}
          </Txt>
          <Txt color="textMuted">{fiatAmount !== null ? `≈ ${formatFiat(fiatAmount, currency, locale)}` : ' '}</Txt>
        </View>
        {lookalike ? (
          <Banner kind="warning" title={t('confirm.lookalikeTitle')} text={t('confirm.lookalikeText', { known: lookalike })}>
            <View style={{ marginTop: space(2) }}>
              <Checkbox checked={checked} onChange={setChecked} label={t('confirm.lookalikeCheck')} />
            </View>
          </Banner>
        ) : null}
        {self ? <Banner kind="warning" text={t('confirm.selfSend')} /> : null}
        <Card style={{ gap: space(4) }}>
          <Row label={t('confirm.asset')} value={`${asset.symbol} · ${asset.name}`} />
          <Row label={t('confirm.network')} value={asset.network} />
          <Row label={t('confirm.to')} value={draft.to} mono />
          <View style={{ gap: 2 }}>
            <Txt variant="caption" color="textMuted">
              {t('confirm.fee')}
            </Txt>
            {fee.isLoading ? (
              <Skeleton width={140} />
            ) : (
              <Txt>
                {feeValue !== null ? `≈ ${formatCrypto(feeValue, feeAsset.id, locale)}` : t('send.feeUnavailable')}
                {fiatFee !== null ? <Txt color="textMuted">{`  (${formatFiat(fiatFee, currency, locale)})`}</Txt> : null}
              </Txt>
            )}
            {fee.data?.tron?.activation ? (
              <Txt variant="caption" color="warning">
                {t('confirm.activation')}
              </Txt>
            ) : null}
            {fee.data?.tron && asset.id === 'usdt-nile' ? (
              <Txt variant="caption" color="textMuted">
                {t('confirm.energy', { energy: fee.data.tron.energy.toString() })}
              </Txt>
            ) : null}
          </View>
          <Row label={t('confirm.total')} value={total} bold />
        </Card>
        {fee.isError ? <Banner kind="error" text={t('send.feeUnavailable')} /> : null}
        {blockError ? <Banner kind="error" text={blockError} /> : null}
      </View>
    </Screen>
  );
}
