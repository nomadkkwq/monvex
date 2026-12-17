import { View } from 'react-native';
import { Txt } from './components';
import { useTheme } from './theme';

export function ContactAvatar({ name, size = 38 }: { name: string; size?: number }) {
  const { colors } = useTheme();
  const initials = name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((w) => w[0]?.toUpperCase() ?? '')
    .join('');
  return (
    <View style={{ width: size, height: size, borderRadius: size / 2, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
      <Txt weight="600" style={{ fontSize: size * 0.36 }}>
        {initials || '?'}
      </Txt>
    </View>
  );
}
