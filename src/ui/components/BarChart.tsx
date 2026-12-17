import { View } from 'react-native';
import { useProgress } from '../motion';
import { space, useTheme } from '../theme';
import { Txt } from './Txt';

type Bar = { label: string; a: number; b: number };

export function BarChart({ bars, height = 140, colorA, colorB, animateKey = '' }: { bars: Bar[]; height?: number; colorA: string; colorB: string; animateKey?: string }) {
  const { colors } = useTheme();
  const max = Math.max(1e-9, ...bars.flatMap((x) => [x.a, x.b]));
  const p = useProgress(`${animateKey}:${bars.length}:${max.toFixed(2)}`, 900);
  const dense = bars.length > 12;
  const barWidth = dense ? 3 : 9;
  return (
    <View>
      <View style={{ height, flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'space-between', borderBottomWidth: 1, borderBottomColor: colors.border }}>
        {bars.map((x, i) => {
          const stagger = Math.max(0, Math.min(1, p * 1.4 - (i / bars.length) * 0.4));
          const ha = x.a > 0 ? Math.max(3, (x.a / max) * (height - 6) * stagger) : 0;
          const hb = x.b > 0 ? Math.max(3, (x.b / max) * (height - 6) * stagger) : 0;
          return (
            <View key={i} style={{ flex: 1, flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'center', gap: dense ? 1 : 3 }}>
              <View style={{ width: barWidth, height: ha || 2, borderRadius: barWidth, backgroundColor: ha ? colorA : colors.surface3 }} />
              <View style={{ width: barWidth, height: hb || 2, borderRadius: barWidth, backgroundColor: hb ? colorB : colors.surface3 }} />
            </View>
          );
        })}
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', marginTop: space(2) }}>
        {bars.map((x, i) => (
          <View key={i} style={{ flex: 1, alignItems: 'center' }}>
            <Txt variant="caption" color="textFaint" style={{ fontSize: 10 }} numberOfLines={1}>
              {!dense || i % 5 === 0 || i === bars.length - 1 ? x.label : ''}
            </Txt>
          </View>
        ))}
      </View>
    </View>
  );
}
