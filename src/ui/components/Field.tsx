import type { ReactNode } from 'react';
import { Platform, TextInput, View, type TextInputProps } from 'react-native';
import { FONT, MONO_FONT, radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Props = TextInputProps & { label?: string; error?: string | null; hint?: string | null; right?: ReactNode; mono?: boolean };

export function Field({ label, error, hint, right, mono, style, ...rest }: Props) {
  const { colors } = useTheme();
  return (
    <View style={{ gap: space(1.5) }}>
      {label ? (
        <Txt variant="caption" color="textMuted">
          {label}
        </Txt>
      ) : null}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          backgroundColor: colors.surface2,
          borderRadius: radius.md,
          borderWidth: 1,
          borderColor: error ? colors.danger : colors.border,
          paddingHorizontal: space(4),
          minHeight: 56,
          gap: space(2),
        }}
      >
        <TextInput
          placeholderTextColor={colors.textMuted}
          accessibilityLabel={label}
          style={[
            { flex: 1, minWidth: 0, color: colors.text, fontSize: 16, fontFamily: FONT.medium, paddingVertical: space(3), textAlign: 'auto', writingDirection: 'ltr', outlineStyle: 'none' } as object,
            mono ? { fontFamily: Platform.select(MONO_FONT), fontSize: 14 } : null,
            style,
          ]}
          {...rest}
        />
        {right}
      </View>
      {error ? (
        <Txt variant="caption" color="danger" accessibilityLiveRegion="polite">
          {error}
        </Txt>
      ) : hint ? (
        <Txt variant="caption" color="textMuted">
          {hint}
        </Txt>
      ) : null}
    </View>
  );
}
