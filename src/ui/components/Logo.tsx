import Svg, { Polygon } from 'react-native-svg';
import { useTheme } from '../theme';

export function Logo({ size = 96 }: { size?: number }) {
  const { colors } = useTheme();
  return (
    <Svg width={size} height={size} viewBox="0 0 100 100" accessibilityRole="image">
      <Polygon points="19,77 19,25 31,25 50,47 50,64 31,42 31,77" fill={colors.text} />
      <Polygon points="50,47 69,25 81,25 81,77 69,77 69,42 50,64" fill={colors.highlight} />
    </Svg>
  );
}
