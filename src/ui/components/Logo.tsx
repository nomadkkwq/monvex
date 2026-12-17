import Svg, { Path } from 'react-native-svg';
import { useTheme } from '../theme';

export function Logo({ size = 96 }: { size?: number }) {
  const { colors } = useTheme();
  return (
    <Svg width={size} height={size} viewBox="0 0 100 100" accessibilityRole="image">
      <Path d="M50 6 L86 20 V48 C86 70 70 86 50 94 C30 86 14 70 14 48 V20 Z" fill={colors.highlight} />
      <Path d="M50 20 L74 29.5 V48 C74 63 64 74 50 80 Z" fill="#FFFFFF" opacity={0.92} />
      <Path d="M50 20 L26 29.5 V48 C26 63 36 74 50 80 Z" fill="#FFFFFF" opacity={0.35} />
    </Svg>
  );
}
