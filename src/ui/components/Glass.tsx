import { useId, type ReactNode } from 'react';
import { StyleSheet, View, type ViewStyle } from 'react-native';
import Svg, { Defs, LinearGradient, RadialGradient, Rect, Stop } from 'react-native-svg';
import { radius as R, useTheme } from '../theme';

type Props = { children?: ReactNode; style?: ViewStyle | ViewStyle[]; radius?: number; glow?: boolean };

export function GlassFill({ radius = R.lg, glow }: { radius?: number; glow?: boolean }) {
  const { colors, isDark } = useTheme();
  const id = useId().replace(/[^a-zA-Z0-9]/g, '');
  return (
    <View pointerEvents="none" style={[StyleSheet.absoluteFill, { borderRadius: radius, overflow: 'hidden' }]}>
      <Svg width="100%" height="100%">
        <Defs>
          <LinearGradient id={`g${id}`} x1="0" y1="0" x2="1" y2="1">
            <Stop offset="0" stopColor={colors.glassFrom} />
            <Stop offset="1" stopColor={colors.glassTo} />
          </LinearGradient>
          <RadialGradient id={`h${id}`} cx="0.15" cy="0" r="0.9">
            <Stop offset="0" stopColor="#FFFFFF" stopOpacity={isDark ? (glow ? 0.1 : 0.05) : 0.6} />
            <Stop offset="1" stopColor="#FFFFFF" stopOpacity={0} />
          </RadialGradient>
        </Defs>
        <Rect width="100%" height="100%" fill={`url(#g${id})`} />
        <Rect width="100%" height="100%" fill={`url(#h${id})`} />
      </Svg>
    </View>
  );
}

export function Glass({ children, style, radius = R.lg, glow }: Props) {
  const { colors } = useTheme();
  return (
    <View style={[{ borderRadius: radius, borderWidth: 1, borderColor: colors.border, overflow: 'hidden' }, style]}>
      <GlassFill radius={radius} glow={glow} />
      {children}
    </View>
  );
}
