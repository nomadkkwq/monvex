import { useId } from 'react';
import { View } from 'react-native';
import Svg, { Circle, Defs, LinearGradient, Stop } from 'react-native-svg';
import { getAsset } from '@/config';
import { FONT, useTheme } from '../theme';
import { Txt } from './Txt';

export function AssetIcon({ assetId, size = 40, badge = true }: { assetId: string; size?: number; badge?: boolean }) {
  const { colors } = useTheme();
  const asset = getAsset(assetId);
  const id = useId().replace(/[^a-zA-Z0-9]/g, '');
  const color = asset?.color ?? '#555555';
  const network = asset && !asset.native ? getAsset(asset.feeAsset) : undefined;
  const badgeSize = Math.round(size * 0.42);
  return (
    <View accessible={false} style={{ width: size, height: size }}>
      <Svg width={size} height={size} style={{ position: 'absolute' }}>
        <Defs>
          <LinearGradient id={`c${id}`} x1="0" y1="0" x2="1" y2="1">
            <Stop offset="0" stopColor={color} stopOpacity={1} />
            <Stop offset="1" stopColor={color} stopOpacity={0.72} />
          </LinearGradient>
        </Defs>
        <Circle cx={size / 2} cy={size / 2} r={size / 2} fill={`url(#c${id})`} />
        <Circle cx={size / 2} cy={size / 2} r={size / 2 - 0.5} fill="none" stroke="#FFFFFF" strokeOpacity={0.18} />
      </Svg>
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
        <Txt style={{ color: '#FFFFFF', fontSize: size * 0.46, lineHeight: size * 0.6, fontFamily: FONT.bold }} maxFontSizeMultiplier={1}>
          {asset?.glyph ?? '?'}
        </Txt>
      </View>
      {badge && network ? (
        <View
          style={{
            position: 'absolute',
            end: -2,
            bottom: -2,
            width: badgeSize,
            height: badgeSize,
            borderRadius: badgeSize / 2,
            backgroundColor: network.color,
            borderWidth: 2,
            borderColor: colors.bg,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Txt style={{ color: '#FFFFFF', fontSize: badgeSize * 0.5, lineHeight: badgeSize * 0.62, fontFamily: FONT.bold }} maxFontSizeMultiplier={1}>
            {network.glyph}
          </Txt>
        </View>
      ) : null}
    </View>
  );
}
