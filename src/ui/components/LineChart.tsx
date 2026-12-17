import { useId, useMemo, useState } from 'react';
import { View, type GestureResponderEvent, type LayoutChangeEvent } from 'react-native';
import Svg, { Circle, Defs, Line, LinearGradient, Path, Stop } from 'react-native-svg';
import { PulseDot, useProgress } from '../motion';
import { useTheme } from '../theme';

type Props = {
  values: number[];
  height?: number;
  color?: string;
  onScrub?: (index: number | null) => void;
};

function smoothPath(points: [number, number][]) {
  if (points.length < 2) return '';
  let d = `M${points[0][0]},${points[0][1]}`;
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[i - 1] ?? points[i];
    const p1 = points[i];
    const p2 = points[i + 1];
    const p3 = points[i + 2] ?? p2;
    const c1x = p1[0] + (p2[0] - p0[0]) / 6;
    const c1y = p1[1] + (p2[1] - p0[1]) / 6;
    const c2x = p2[0] - (p3[0] - p1[0]) / 6;
    const c2y = p2[1] - (p3[1] - p1[1]) / 6;
    d += ` C${c1x.toFixed(2)},${c1y.toFixed(2)} ${c2x.toFixed(2)},${c2y.toFixed(2)} ${p2[0].toFixed(2)},${p2[1].toFixed(2)}`;
  }
  return d;
}

export function LineChart({ values, height = 150, color, onScrub }: Props) {
  const { colors } = useTheme();
  const stroke = color ?? colors.highlight;
  const id = useId().replace(/[^a-zA-Z0-9]/g, '');
  const [width, setWidth] = useState(0);
  const [active, setActive] = useState<number | null>(null);
  const pad = 8;

  const points = useMemo<[number, number][]>(() => {
    if (!width || values.length < 2) return [];
    const lo = Math.min(...values);
    const hi = Math.max(...values);
    const span = Math.max(hi - lo, Math.abs(hi) * 0.04) || 1;
    const min = (lo + hi) / 2 - span / 2;
    const top = pad + 6;
    const bottom = height - pad;
    return values.map((v, i) => [(i / (values.length - 1)) * width, bottom - ((v - min) / span) * (bottom - top)]);
  }, [values, width, height]);

  const line = smoothPath(points);
  const area = points.length ? `${line} L${width},${height} L0,${height} Z` : '';
  const marker = active !== null ? points[active] : points[points.length - 1];
  const revealKey = `${values.length}:${values[0]?.toFixed(4)}:${values[values.length - 1]?.toFixed(4)}`;
  const p = useProgress(revealKey, 1000);
  const done = p >= 1;

  const pick = (e: GestureResponderEvent) => {
    if (!width || !points.length) return;
    const x = Math.max(0, Math.min(width, e.nativeEvent.locationX));
    const index = Math.round((x / width) * (points.length - 1));
    setActive(index);
    onScrub?.(index);
  };
  const release = () => {
    setActive(null);
    onScrub?.(null);
  };

  return (
    <View
      style={{ height }}
      onLayout={(e: LayoutChangeEvent) => setWidth(e.nativeEvent.layout.width)}
      onStartShouldSetResponder={() => true}
      onMoveShouldSetResponder={() => true}
      onResponderGrant={pick}
      onResponderMove={pick}
      onResponderRelease={release}
      onResponderTerminate={release}
      accessible={false}
    >
      {width ? (
        <View style={{ width: Math.max(1, width * p), height, overflow: 'hidden' }}>
        <Svg width={width} height={height}>
          <Defs>
            <LinearGradient id={`a${id}`} x1="0" y1="0" x2="0" y2="1">
              <Stop offset="0" stopColor={stroke} stopOpacity={0.32} />
              <Stop offset="0.7" stopColor={stroke} stopOpacity={0.05} />
              <Stop offset="1" stopColor={stroke} stopOpacity={0} />
            </LinearGradient>
          </Defs>
          {[0.25, 0.5, 0.75].map((f) => (
            <Line key={f} x1={0} x2={width} y1={height * f} y2={height * f} stroke={colors.border} strokeDasharray="3 5" strokeWidth={1} />
          ))}
          {area ? <Path d={area} fill={`url(#a${id})`} /> : null}
          {line ? <Path d={line} stroke={stroke} strokeWidth={2.2} fill="none" strokeLinejoin="round" strokeLinecap="round" /> : null}
          {active !== null && marker ? <Line x1={marker[0]} x2={marker[0]} y1={0} y2={height} stroke={colors.borderStrong} strokeWidth={1} /> : null}
          {marker && (done || active !== null) ? (
            <>
              <Circle cx={marker[0]} cy={marker[1]} r={9} fill={stroke} opacity={0.22} />
              <Circle cx={marker[0]} cy={marker[1]} r={4.5} fill={stroke} stroke={colors.bg} strokeWidth={2} />
            </>
          ) : null}
        </Svg>
        </View>
      ) : null}
      {marker && done && active === null ? <PulseDot x={marker[0]} y={marker[1]} color={stroke} /> : null}
    </View>
  );
}
