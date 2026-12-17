import type { ReactNode } from 'react';
import { Pressable, View, type ViewStyle } from 'react-native';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { GlassFill } from './Glass';

type Props = { children: ReactNode; style?: ViewStyle; onPress?: () => void; accessibilityLabel?: string; glass?: boolean };

export function Card({ children, style, onPress, accessibilityLabel, glass = true }: Props) {
  const { colors } = useTheme();
  const base: ViewStyle = {
    backgroundColor: glass ? 'transparent' : colors.surface,
    borderRadius: radius.md,
    borderWidth: 1,
    borderColor: colors.border,
    padding: space(4),
    overflow: 'hidden',
  };
  const fill = glass ? <GlassFill radius={radius.md} /> : null;
  if (!onPress)
    return (
      <View style={[base, style]}>
        {fill}
        {children}
      </View>
    );
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={accessibilityLabel}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => [base, { opacity: pressed ? 0.85 : 1 }, style]}
    >
      {fill}
      {children}
    </Pressable>
  );
}
