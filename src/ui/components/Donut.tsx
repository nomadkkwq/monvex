import type { ReactNode } from 'react';
import { View } from 'react-native';
import Svg, { Circle, G } from 'react-native-svg';
import { useProgress } from '../motion';
import { useTheme } from '../theme';

type Segment = { value: number; color: string };

export function Donut({ segments, size = 150, thickness = 14, gap = 0.012, animateKey = '', children }: { segments: Segment[]; size?: number; thickness?: number; gap?: number; animateKey?: string; children?: ReactNode }) {
  const { colors } = useTheme();
  const p = useProgress(`${animateKey}:${segments.map((s) => s.value.toFixed(3)).join(',')}`, 1100);
  const r = (size - thickness) / 2;
  const c = 2 * Math.PI * r;
  const total = segments.reduce((sum, s) => sum + Math.max(0, s.value), 0) || 1;
  const visible = segments.filter((s) => s.value > 0);
  const useGap = visible.length > 1 ? gap : 0;
  let offset = 0;

  return (
    <View style={{ width: size, height: size, alignItems: 'center', justifyContent: 'center' }}>
      <Svg width={size} height={size} style={{ position: 'absolute' }}>
        <Circle cx={size / 2} cy={size / 2} r={r} stroke={colors.surface3} strokeWidth={thickness} fill="none" />
        <G rotation={-90} origin={`${size / 2}, ${size / 2}`}>
          {visible.map((s, i) => {
            const frac = (Math.max(0, s.value) / total) * p;
            const len = Math.max(0, frac - useGap) * c;
            const el = (
              <Circle
                key={i}
                cx={size / 2}
                cy={size / 2}
                r={r}
                stroke={s.color}
                strokeWidth={thickness}
                fill="none"
                strokeLinecap={visible.length > 1 ? 'butt' : 'round'}
                strokeDasharray={`${len} ${c}`}
                strokeDashoffset={-offset * c}
              />
            );
            offset += frac;
            return el;
          })}
        </G>
      </Svg>
      {children}
    </View>
  );
}
