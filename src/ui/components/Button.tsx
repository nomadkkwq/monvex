import { ActivityIndicator, Pressable, View, type ViewStyle } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Props = {
  title: string;
  onPress: () => void;
  variant?: 'primary' | 'accent' | 'secondary' | 'danger' | 'ghost';
  disabled?: boolean;
  loading?: boolean;
  icon?: keyof typeof Ionicons.glyphMap;
  style?: ViewStyle;
  accessibilityHint?: string;
  compact?: boolean;
};

export function Button({ title, onPress, variant = 'primary', disabled, loading, icon, style, accessibilityHint, compact }: Props) {
  const { colors } = useTheme();
  const palette = {
    primary: { bg: colors.accent, fg: colors.accentText, border: 'transparent' },
    accent: { bg: colors.highlight, fg: colors.highlightText, border: 'transparent' },
    danger: { bg: colors.danger, fg: '#FFFFFF', border: 'transparent' },
    secondary: { bg: colors.surface2, fg: colors.text, border: colors.border },
    ghost: { bg: 'transparent', fg: colors.text, border: 'transparent' },
  }[variant];
  const inactive = disabled || loading;
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={title}
      accessibilityHint={accessibilityHint}
      accessibilityState={{ disabled: !!inactive, busy: !!loading }}
      disabled={inactive}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => [
        {
          minHeight: compact ? 44 : 54,
          borderRadius: radius.pill,
          backgroundColor: palette.bg,
          borderWidth: 1,
          borderColor: palette.border,
          alignItems: 'center',
          justifyContent: 'center',
          paddingHorizontal: space(compact ? 4 : 5),
          paddingVertical: space(2),
          opacity: disabled ? 0.4 : pressed ? 0.82 : 1,
          transform: [{ scale: pressed && !inactive ? 0.985 : 1 }],
        },
        style,
      ]}
    >
      {loading ? (
        <ActivityIndicator color={palette.fg} />
      ) : (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
          {icon ? <Ionicons name={icon} size={compact ? 17 : 19} color={palette.fg} /> : null}
          <Txt weight="600" style={{ color: palette.fg, fontSize: compact ? 14 : 15.5 }} align="center">
            {title}
          </Txt>
        </View>
      )}
    </Pressable>
  );
}
