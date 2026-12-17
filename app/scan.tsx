import { useEffect, useRef, useState } from 'react';
import { Platform, View } from 'react-native';
import { router, useLocalSearchParams } from 'expo-router';
import { CameraView, useCameraPermissions } from 'expo-camera';
import * as Clipboard from 'expo-clipboard';
import { useTranslation } from 'react-i18next';
import Animated, { Easing, useAnimatedStyle, useSharedValue, withRepeat, withTiming } from 'react-native-reanimated';
import { APP_SCHEME, getAsset } from '@/config';
import { parsePayment } from '@/core/payment';
import { useSend } from '@/store/send';
import { Banner, Button, Field, IconButton, Screen, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';

const FRAME = 230;

function ScanFrame() {
  const { colors } = useTheme();
  const y = useSharedValue(0);
  useEffect(() => {
    y.value = withRepeat(withTiming(1, { duration: 1800, easing: Easing.inOut(Easing.quad) }), -1, true);
  }, [y]);
  const line = useAnimatedStyle(() => ({ transform: [{ translateY: y.value * (FRAME - 4) }] }));
  const corner = { position: 'absolute' as const, width: 34, height: 34, borderColor: colors.highlight };
  return (
    <View pointerEvents="none" style={{ position: 'absolute', top: 0, bottom: 0, start: 0, end: 0, alignItems: 'center', justifyContent: 'center' }}>
      <View style={{ width: FRAME, height: FRAME }}>
        <View style={[corner, { top: 0, left: 0, borderTopWidth: 4, borderLeftWidth: 4, borderTopLeftRadius: 18 }]} />
        <View style={[corner, { top: 0, right: 0, borderTopWidth: 4, borderRightWidth: 4, borderTopRightRadius: 18 }]} />
        <View style={[corner, { bottom: 0, left: 0, borderBottomWidth: 4, borderLeftWidth: 4, borderBottomLeftRadius: 18 }]} />
        <View style={[corner, { bottom: 0, right: 0, borderBottomWidth: 4, borderRightWidth: 4, borderBottomRightRadius: 18 }]} />
        <Animated.View style={[{ position: 'absolute', left: 14, right: 14, height: 3, borderRadius: 2, backgroundColor: colors.highlight, shadowColor: colors.highlight, shadowOpacity: 0.9, shadowRadius: 10 }, line]} />
      </View>
    </View>
  );
}

export default function Scan() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const { assetId, mode } = useLocalSearchParams<{ assetId?: string; mode?: string }>();
  const [permission, request] = useCameraPermissions();
  const handled = useRef(false);
  const [manual, setManual] = useState('');
  const [error, setError] = useState<string | null>(null);
  const asset = getAsset(assetId ?? '');
  const pay = mode === 'pay' || !asset;

  const handle = (data: string) => {
    if (handled.current) return;
    if (!pay && asset) {
      handled.current = true;
      haptics.success();
      useSend.getState().setScanned({ assetId: asset.id, value: data });
      router.back();
      return;
    }
    const req = parsePayment(data);
    if (!req) {
      haptics.error();
      setError(t('pay.invalid'));
      return;
    }
    handled.current = true;
    haptics.success();
    if (req.assetId && getAsset(req.assetId)?.canSend) {
      router.replace({ pathname: '/send/[id]', params: { id: req.assetId, to: req.to, amount: req.amount ?? '', fromQr: '1' } });
    } else {
      router.replace({ pathname: '/send', params: { to: req.to } });
    }
  };

  const camera = permission?.granted ? (
    <View style={{ height: 320, borderRadius: radius.lg, overflow: 'hidden', backgroundColor: '#000000' }}>
      <CameraView style={{ flex: 1 }} facing="back" barcodeScannerSettings={{ barcodeTypes: ['qr'] }} onBarcodeScanned={({ data }) => handle(data)} />
      <ScanFrame />
    </View>
  ) : (
    <View style={{ height: 320, borderRadius: radius.lg, overflow: 'hidden', backgroundColor: colors.surface, borderWidth: 1, borderColor: colors.border, alignItems: 'center', justifyContent: 'center', gap: space(4), padding: space(6) }}>
      <ScanFrame />
      <Txt align="center" color="textMuted">
        {t('scan.permission')}
      </Txt>
      {permission ? <Button title={t('scan.allow')} onPress={request} compact /> : null}
    </View>
  );

  return (
    <Screen back title={pay ? t('pay.scanTitle') : t('scan.title')}>
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        {camera}
        <Txt align="center" color="textMuted" variant="caption">
          {pay ? t('pay.scanHint') : t('scan.hint')}
        </Txt>
        {pay ? (
          <View style={{ gap: space(3) }}>
            <Field
              label={t('pay.manualLabel')}
              value={manual}
              onChangeText={(v) => {
                setManual(v);
                setError(null);
              }}
              placeholder={`${APP_SCHEME}:pay?… / 0x… / T…`}
              mono
              autoCapitalize="none"
              autoCorrect={false}
              error={error}
              right={
                <IconButton
                  name="clipboard-outline"
                  size={20}
                  label={t('send.paste')}
                  onPress={async () => {
                    const text = await Clipboard.getStringAsync();
                    if (text) {
                      setManual(text.trim());
                      setError(null);
                    }
                  }}
                />
              }
            />
            <Button title={t('common.continue')} disabled={!manual.trim()} onPress={() => handle(manual)} />
            {Platform.OS === 'web' ? <Banner kind="info" text={t('pay.webHint')} /> : null}
          </View>
        ) : null}
      </View>
    </Screen>
  );
}
