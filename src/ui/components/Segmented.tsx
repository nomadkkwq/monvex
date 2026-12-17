import { Pressable, View } from 'react-native';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Option<T extends string | number> = { value: T; label: string; disabled?: boolean };

export function Segmented<T extends string | number>({ options, value, onChange }: { options: Option<T>[]; value: T; onChange: (v: T) => void }) {
  const { colors } = useTheme();
  return (
    <View style={{ flexDirection: 'row', backgroundColor: colors.surface2, borderRadius: radius.pill, padding: 3, gap: 3, flexWrap: 'wrap', borderWidth: 1, borderColor: colors.border }}>
      {options.map((o) => {
        const active = o.value === value;
        return (
          <Pressable
            key={String(o.value)}
            accessibilityRole="button"
            accessibilityState={{ selected: active, disabled: o.disabled }}
            accessibilityLabel={o.label}
            disabled={o.disabled}
            onPress={() => {
              haptics.tap();
              onChange(o.value);
            }}
            style={{
              flexGrow: 1,
              minWidth: 60,
              paddingVertical: space(2),
              paddingHorizontal: space(2),
              borderRadius: radius.pill,
              backgroundColor: active ? colors.accent : 'transparent',
              alignItems: 'center',
              opacity: o.disabled ? 0.4 : 1,
            }}
          >
            <Txt variant="caption" weight="600" style={{ color: active ? colors.accentText : colors.text }} numberOfLines={1}>
              {o.label}
            </Txt>
          </Pressable>
        );
      })}
    </View>
  );
}
