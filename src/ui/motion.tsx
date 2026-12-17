import { useEffect, useRef, useState, type ReactNode } from 'react';
import { View, type StyleProp, type ViewStyle } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import Animated, {
  Easing,
  FadeInDown,
  useAnimatedStyle,
  useReducedMotion,
  useSharedValue,
  withDelay,
  withRepeat,
  withSequence,
  withSpring,
  withTiming,
} from 'react-native-reanimated';
import { Txt } from './components/Txt';
import { useTheme } from './theme';

export function Appear({ children, delay = 0, style }: { children: ReactNode; delay?: number; style?: StyleProp<ViewStyle> }) {
  return (
    <Animated.View entering={FadeInDown.duration(460).delay(delay).easing(Easing.out(Easing.cubic))} style={style}>
      {children}
    </Animated.View>
  );
}

export function useCountUp(target: number, duration = 750) {
  const reduce = useReducedMotion();
  const [value, setValue] = useState(target);
  const from = useRef(target);
  const first = useRef(true);

  useEffect(() => {
    if (reduce || !Number.isFinite(target)) {
      setValue(target);
      from.current = target;
      return;
    }
    const start = first.current ? 0 : from.current;
    first.current = false;
    if (start === target) return;
    const t0 = Date.now();
    let raf = 0;
    const tick = () => {
      const p = Math.min(1, (Date.now() - t0) / duration);
      const eased = 1 - Math.pow(1 - p, 3);
      const v = start + (target - start) * eased;
      from.current = v;
      setValue(v);
      if (p < 1) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [target, duration, reduce]);

  return value;
}

export function useProgress(key: string, duration = 900) {
  const reduce = useReducedMotion();
  const [p, setP] = useState(reduce ? 1 : 0);
  useEffect(() => {
    if (reduce) {
      setP(1);
      return;
    }
    setP(0);
    const t0 = Date.now();
    let raf = 0;
    const tick = () => {
      const x = Math.min(1, (Date.now() - t0) / duration);
      setP(1 - Math.pow(1 - x, 3));
      if (x < 1) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [key, duration, reduce]);
  return p;
}

export function SuccessMark({ size = 96, tone = 'success' }: { size?: number; tone?: 'success' | 'highlight' }) {
  const { colors } = useTheme();
  const color = colors[tone];
  const scale = useSharedValue(0.4);
  const check = useSharedValue(0);
  const ring = useSharedValue(0);

  useEffect(() => {
    scale.value = withSpring(1, { damping: 11, stiffness: 160 });
    check.value = withDelay(180, withSpring(1, { damping: 12, stiffness: 180 }));
    ring.value = withDelay(250, withRepeat(withSequence(withTiming(1, { duration: 1400, easing: Easing.out(Easing.quad) }), withTiming(0, { duration: 0 })), 3));
  }, [scale, check, ring]);

  const body = useAnimatedStyle(() => ({ transform: [{ scale: scale.value }] }));
  const mark = useAnimatedStyle(() => ({ opacity: check.value, transform: [{ scale: 0.6 + 0.4 * check.value }, { rotate: `${(1 - check.value) * -30}deg` }] }));
  const pulse = useAnimatedStyle(() => ({ opacity: 0.45 * (1 - ring.value), transform: [{ scale: 1 + ring.value * 0.7 }] }));

  return (
    <View style={{ width: size * 1.8, height: size * 1.8, alignItems: 'center', justifyContent: 'center' }} accessible={false}>
      <Animated.View style={[{ position: 'absolute', width: size, height: size, borderRadius: size / 2, borderWidth: 2, borderColor: color }, pulse]} />
      <Animated.View style={[{ width: size, height: size, borderRadius: size / 2, backgroundColor: color + '24', borderWidth: 1, borderColor: color + '66', alignItems: 'center', justifyContent: 'center' }, body]}>
        <Animated.View style={mark}>
          <Ionicons name="checkmark" size={size * 0.52} color={color} />
        </Animated.View>
      </Animated.View>
    </View>
  );
}

export function PulseDot({ x, y, color, visible = true }: { x: number; y: number; color: string; visible?: boolean }) {
  const t = useSharedValue(0);
  useEffect(() => {
    t.value = withRepeat(withTiming(1, { duration: 1600, easing: Easing.out(Easing.quad) }), -1, false);
  }, [t]);
  const style = useAnimatedStyle(() => ({ opacity: 0.5 * (1 - t.value), transform: [{ scale: 0.6 + t.value * 1.6 }] }));
  if (!visible) return null;
  return <Animated.View pointerEvents="none" style={[{ position: 'absolute', left: x - 10, top: y - 10, width: 20, height: 20, borderRadius: 10, backgroundColor: color }, style]} />;
}

export function CountText({ value, format, ...rest }: { value: number; format: (v: number) => string } & Omit<React.ComponentProps<typeof Txt>, 'children'>) {
  const v = useCountUp(value);
  return <Txt {...rest}>{format(v)}</Txt>;
}
