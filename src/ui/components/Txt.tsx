import { Platform, Text, type TextProps, type TextStyle } from 'react-native';
import { font, fontFor, MONO_FONT, useTheme, type Colors } from '../theme';

type Variant = 'balance' | 'h1' | 'h2' | 'body' | 'caption' | 'mono';

type Props = TextProps & {
  variant?: Variant;
  color?: keyof Colors;
  weight?: TextStyle['fontWeight'];
  align?: TextStyle['textAlign'];
};

export function Txt({ variant = 'body', color = 'text', weight, align, style, ...rest }: Props) {
  const { colors } = useTheme();
  const base: TextStyle =
    variant === 'mono'
      ? { fontSize: 14, lineHeight: 21, fontFamily: Platform.select(MONO_FONT) }
      : {
          fontSize: font[variant].size,
          lineHeight: Math.round(font[variant].size * (variant === 'balance' ? 1.15 : 1.35)),
          letterSpacing: font[variant].tracking,
          fontFamily: fontFor(weight ?? font[variant].weight),
        };
  return (
    <Text
      maxFontSizeMultiplier={variant === 'balance' ? 1.3 : 1.8}
      style={[base, { color: colors[color], textAlign: align ?? 'auto', writingDirection: 'auto' }, style]}
      {...rest}
    />
  );
}
