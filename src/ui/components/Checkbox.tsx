import { Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

export function Checkbox({ checked, onChange, label }: { checked: boolean; onChange: (v: boolean) => void; label: string }) {
  const { colors } = useTheme();
  return (
    <Pressable
      accessibilityRole="checkbox"
      accessibilityState={{ checked }}
      accessibilityLabel={label}
      onPress={() => {
        haptics.tap();
        onChange(!checked);
      }}
      style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), padding: space(4), borderRadius: radius.md, backgroundColor: colors.surface }}
    >
      <View
        style={{
          width: 24,
          height: 24,
          borderRadius: 6,
          borderWidth: 2,
          borderColor: checked ? colors.accent : colors.textMuted,
          backgroundColor: checked ? colors.accent : 'transparent',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        {checked ? <Ionicons name="checkmark" size={16} color={colors.accentText} /> : null}
      </View>
      <Txt style={{ flex: 1 }}>{label}</Txt>
    </Pressable>
  );
}
