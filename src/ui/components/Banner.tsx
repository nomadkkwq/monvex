import type { ReactNode } from 'react';
import { View, type ViewStyle } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Props = { kind?: 'info' | 'warning' | 'error' | 'success'; title?: string; text: string; children?: ReactNode; style?: ViewStyle };

export function Banner({ kind = 'info', title, text, children, style }: Props) {
  const { colors } = useTheme();
  const tone = kind === 'warning' ? colors.warning : kind === 'error' ? colors.danger : kind === 'success' ? colors.success : colors.accent;
  const icon = kind === 'warning' ? 'warning' : kind === 'error' ? 'alert-circle' : kind === 'success' ? 'checkmark-circle' : 'information-circle';
  return (
    <View
      accessibilityRole="alert"
      style={[
        { flexDirection: 'row', gap: space(3), padding: space(3), borderRadius: radius.sm, borderWidth: 1, borderColor: tone, backgroundColor: tone + '1F' },
        style,
      ]}
    >
      <Ionicons name={icon} size={20} color={tone} style={{ marginTop: 1 }} />
      <View style={{ flex: 1, gap: 2 }}>
        {title ? <Txt weight="600">{title}</Txt> : null}
        <Txt variant="caption" style={{ lineHeight: 18 }}>
          {text}
        </Txt>
        {children}
      </View>
    </View>
  );
}
