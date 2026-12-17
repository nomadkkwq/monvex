import { I18nManager, Pressable, type ViewStyle } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { haptics } from '../haptics';
import { radius, useTheme, type Colors } from '../theme';

type Props = {
  name: keyof typeof Ionicons.glyphMap;
  label: string;
  onPress: () => void;
  color?: keyof Colors;
  size?: number;
  mirrorRtl?: boolean;
  style?: ViewStyle;
  disabled?: boolean;
  round?: boolean;
};

export function IconButton({ name, label, onPress, color = 'text', size = 24, mirrorRtl, style, disabled, round }: Props) {
  const { colors } = useTheme();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={label}
      hitSlop={10}
      disabled={disabled}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => [
        round
          ? { width: 42, height: 42, borderRadius: radius.pill, backgroundColor: colors.surface2, borderWidth: 1, borderColor: colors.border, alignItems: 'center', justifyContent: 'center' }
          : { padding: 6 },
        { opacity: disabled ? 0.4 : pressed ? 0.6 : 1 },
        style,
      ]}
    >
      <Ionicons name={name} size={size} color={colors[color]} style={mirrorRtl ? { transform: [{ scaleX: rtlScale() }] } : undefined} />
    </Pressable>
  );
}

export const rtlScale = () => (!!I18nManager.isRTL ? -1 : 1);
