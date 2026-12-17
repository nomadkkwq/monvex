import { useState } from 'react';
import { Share, View } from 'react-native';
import Animated, { ZoomIn } from 'react-native-reanimated';
import { Redirect, router, useLocalSearchParams } from 'expo-router';
import * as Clipboard from 'expo-clipboard';
import QRCode from 'react-native-qrcode-svg';
import { useTranslation } from 'react-i18next';
import { getAsset, networksOf, type AssetConfig } from '@/config';
import { sanitizeAmountInput } from '@/core/amount';
import { buildPaymentLink } from '@/core/payment';
import { addressFor } from '@/core/chains';
import { useWallet } from '@/store/wallet';
import { AssetIcon, Banner, Button, Card, Field, IconButton, Screen, Segmented, Sheet, Txt, useToast } from '@/ui/components';
import { networkLabel } from '@/ui/components/AssetRow';
import { radius, space } from '@/ui/theme';

export default function ReceiveAsset() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const addresses = useWallet((s) => s.addresses);
  const asset = getAsset(id ?? '');
  if (!asset || !addresses) return <Redirect href="/(tabs)" />;
  return <ReceiveInner asset={asset} address={addressFor(asset.id, addresses)} />;
}

function ReceiveInner({ asset, address }: { asset: AssetConfig; address: string }) {
  const { t } = useTranslation();
  const toast = useToast();
  const [request, setRequest] = useState<string | null>(null);
  const [sheet, setSheet] = useState(false);
  const [input, setInput] = useState('');
  const link = request ? buildPaymentLink(asset.id, address, request) : null;
  const qrValue = link ?? address;
  const head = address.slice(0, 6);
  const tail = address.slice(-6);
  const middle = address.slice(6, -6);

  return (
    <Screen back title={t('receive.title', { symbol: asset.symbol })}>
      <View style={{ alignItems: 'center', gap: space(5), paddingTop: space(3) }}>
        {networksOf(asset.symbol).length > 1 ? (
          <View style={{ alignSelf: 'stretch', gap: space(2) }}>
            <Txt variant="caption" color="textMuted">
              {t('send.networkSelect')}
            </Txt>
            <Segmented
              options={networksOf(asset.symbol).map((n) => ({ value: n.id, label: `${networkLabel(n)} · ${n.chain === 'tron' ? 'TRON' : 'Ethereum'}` }))}
              value={asset.id}
              onChange={(v) => router.setParams({ id: v })}
            />
          </View>
        ) : null}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
          <AssetIcon assetId={asset.id} size={28} />
          <Txt weight="600">
            {asset.symbol} · {asset.network}
          </Txt>
        </View>
        <Animated.View key={qrValue} entering={ZoomIn.springify().damping(15)} accessibilityLabel={t('receive.qrLabel')} style={{ backgroundColor: '#FFFFFF', padding: space(4), borderRadius: radius.lg }}>
          <QRCode value={qrValue} size={220} backgroundColor="#FFFFFF" color="#0A0B0C" ecl="M" />
        </Animated.View>
        {request ? (
          <Card style={{ alignSelf: 'stretch', flexDirection: 'row', alignItems: 'center', gap: space(3) }}>
            <View style={{ flex: 1 }}>
              <Txt variant="caption" color="textMuted">
                {t('pay.requestLabel')}
              </Txt>
              <Txt weight="700" style={{ fontSize: 20 }}>
                {request} {asset.symbol}
              </Txt>
            </View>
            <Button title={t('pay.clear')} variant="secondary" compact onPress={() => setRequest(null)} />
          </Card>
        ) : null}
        <Card style={{ alignSelf: 'stretch' }}>
          <Txt variant="caption" color="textMuted" style={{ marginBottom: space(1) }}>
            {t('receive.yourAddress')}
          </Txt>
          <Txt variant="mono" selectable style={{ writingDirection: 'ltr', textAlign: 'left' }}>
            <Txt variant="mono" color="highlight" weight="700">
              {head}
            </Txt>
            {middle}
            <Txt variant="mono" color="highlight" weight="700">
              {tail}
            </Txt>
          </Txt>
        </Card>
        <View style={{ flexDirection: 'row', gap: space(3), alignSelf: 'stretch' }}>
          <Button
            title={link ? t('pay.copyLink') : t('common.copy')}
            icon={link ? 'link-outline' : 'copy-outline'}
            style={{ flex: 1 }}
            onPress={async () => {
              await Clipboard.setStringAsync(link ?? address);
              toast(link ? t('pay.linkCopied') : t('receive.copied'));
            }}
          />
          <IconButton round name="share-outline" size={20} label={t('common.share')} style={{ width: 54, height: 54 }} onPress={() => Share.share({ message: link ?? address })} />
        </View>
        <Button
          title={request ? t('pay.changeAmount') : t('pay.requestAmount')}
          icon="cash-outline"
          variant="secondary"
          style={{ alignSelf: 'stretch' }}
          onPress={() => {
            setInput(request ?? '');
            setSheet(true);
          }}
        />
        <Banner kind="warning" text={t('receive.warning', { asset: asset.symbol, network: asset.network })} style={{ alignSelf: 'stretch' }} />
        {asset.id === 'usdt-nile' ? <Banner kind="error" text={t('receive.usdtWarning')} style={{ alignSelf: 'stretch' }} /> : null}
      </View>
      <Sheet visible={sheet} onClose={() => setSheet(false)} title={t('pay.requestAmount')}>
        <View style={{ gap: space(4) }}>
          <Field
            label={t('pay.amountLabel', { symbol: asset.symbol })}
            value={input}
            onChangeText={(v) => setInput(sanitizeAmountInput(v, Math.min(asset.decimals, 8)))}
            keyboardType="decimal-pad"
            placeholder="0"
            autoFocus
          />
          <Button
            title={t('pay.createRequest')}
            disabled={!input || Number(input.replace(',', '.')) <= 0}
            onPress={() => {
              setRequest(input.replace(',', '.'));
              setSheet(false);
            }}
          />
        </View>
      </Sheet>
    </Screen>
  );
}
