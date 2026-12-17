import { Pressable, View } from 'react-native';
import { BlurView } from 'expo-blur';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { haptics } from '../haptics';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Props = { words: string[]; hidden: boolean; onReveal: () => void };

export function SeedGrid({ words, hidden, onReveal }: Props) {
  const { t } = useTranslation();
  const { colors, isDark } = useTheme();
  const half = Math.ceil(words.length / 2);
  const columns = [words.slice(0, half), words.slice(half)];
  return (
    <View style={{ borderRadius: radius.md, overflow: 'hidden', backgroundColor: colors.surface }}>
      <View style={{ flexDirection: 'row', direction: 'ltr', padding: space(4), gap: space(4) }} importantForAccessibility={hidden ? 'no-hide-descendants' : 'auto'}>
        {columns.map((col, c) => (
          <View key={c} style={{ flex: 1, gap: space(2) }}>
            {col.map((w, i) => {
              const n = c * half + i + 1;
              return (
                <View key={n} style={{ flexDirection: 'row', alignItems: 'center', gap: space(2), backgroundColor: colors.surface2, borderRadius: radius.sm, paddingVertical: space(2.5), paddingHorizontal: space(3) }}>
                  <Txt variant="caption" color="textMuted" style={{ width: 22 }}>
                    {n}.
                  </Txt>
                  <Txt weight="600" selectable={false}>
                    {hidden ? '••••••' : w}
                  </Txt>
                </View>
              );
            })}
          </View>
        ))}
      </View>
      {hidden ? (
        <BlurView intensity={40} tint={isDark ? 'dark' : 'light'} style={{ position: 'absolute', top: 0, bottom: 0, start: 0, end: 0 }}>
          <Pressable
            accessibilityRole="button"
            accessibilityLabel={t('seed.reveal')}
            onPress={() => {
              haptics.tap();
              onReveal();
            }}
            style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: space(2) }}
          >
            <Ionicons name="eye-outline" size={32} color={colors.text} />
            <Txt weight="600">{t('seed.reveal')}</Txt>
          </Pressable>
        </BlurView>
      ) : null}
    </View>
  );
}
