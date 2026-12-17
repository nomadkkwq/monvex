import type { ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { haptics } from '../haptics';
import { space, useTheme, type Colors } from '../theme';
import { rtlScale } from './IconButton';
import { Txt } from './Txt';

type Props = {
  label: string;
  value?: string;
  icon?: keyof typeof Ionicons.glyphMap;
  onPress?: () => void;
  right?: ReactNode;
  color?: keyof Colors;
  chevron?: boolean;
};

export function ListRow({ label, value, icon, onPress, right, color = 'text', chevron = !!onPress }: Props) {
  const { colors } = useTheme();
  const content = (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3.5), minHeight: 52 }}>
      {icon ? <Ionicons name={icon} size={22} color={colors[color === 'text' ? 'textMuted' : color]} /> : null}
      <Txt style={{ flex: 1 }} color={color}>
        {label}
      </Txt>
      {value ? (
        <Txt color="textMuted" numberOfLines={1} style={{ maxWidth: '50%' }}>
          {value}
        </Txt>
      ) : null}
      {right}
      {chevron ? <Ionicons name="chevron-forward" size={18} color={colors.textMuted} style={{ transform: [{ scaleX: rtlScale() }] }} /> : null}
    </View>
  );
  if (!onPress) return content;
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={value ? `${label}: ${value}` : label}
      onPress={() => {
        haptics.tap();
        onPress();
      }}
      style={({ pressed }) => ({ opacity: pressed ? 0.6 : 1 })}
    >
      {content}
    </Pressable>
  );
}
