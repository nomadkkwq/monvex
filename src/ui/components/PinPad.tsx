import { useEffect, useRef } from 'react';
import { Animated, Pressable, View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { haptics } from '../haptics';
import { space, useTheme } from '../theme';
import { Txt } from './Txt';
import Reanimated, { useAnimatedStyle, useSharedValue, withSequence, withSpring, withTiming } from 'react-native-reanimated';

type Props = {
  value: string;
  onChange: (v: string) => void;
  length?: number;
  disabled?: boolean;
  errorKey?: number;
  biometricIcon?: 'face' | 'finger' | null;
  onBiometric?: () => void;
};

function PinDot({ on }: { on: boolean }) {
  const { colors } = useTheme();
  const scale = useSharedValue(1);
  useEffect(() => {
    if (on) scale.value = withSequence(withTiming(1.35, { duration: 90 }), withSpring(1, { damping: 9, stiffness: 220 }));
  }, [on, scale]);
  const style = useAnimatedStyle(() => ({ transform: [{ scale: scale.value }] }));
  return (
    <Reanimated.View
      style={[
        {
          width: 14,
          height: 14,
          borderRadius: 7,
          backgroundColor: on ? colors.highlight : 'transparent',
          borderWidth: 2,
          borderColor: on ? colors.highlight : colors.borderStrong,
        },
        style,
      ]}
    />
  );
}

export function PinDots({ filled, length = SECURITY.pinLength, errorKey = 0 }: { filled: number; length?: number; errorKey?: number }) {
  const shake = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    if (!errorKey) return;
    Animated.sequence(
      [10, -10, 8, -8, 4, 0].map((v) => Animated.timing(shake, { toValue: v, duration: 50, useNativeDriver: true })),
    ).start();
  }, [errorKey, shake]);
  return (
    <Animated.View
      accessibilityLabel={`${filled}/${length}`}
      style={{ flexDirection: 'row', direction: 'ltr', justifyContent: 'center', gap: space(4), transform: [{ translateX: shake }] }}
    >
      {Array.from({ length }, (_, i) => (
        <PinDot key={i} on={i < filled} />
      ))}
    </Animated.View>
  );
}

export function PinPad({ value, onChange, length = SECURITY.pinLength, disabled, errorKey, biometricIcon, onBiometric }: Props) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const press = (k: string) => {
    if (disabled) return;
    haptics.tap();
    if (k === 'del') onChange(value.slice(0, -1));
    else if (value.length < length) onChange(value + k);
  };
  const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'bio', '0', 'del'];
  return (
    <View style={{ gap: space(8) }}>
      <PinDots filled={value.length} length={length} errorKey={errorKey} />
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', direction: 'ltr', justifyContent: 'center', alignSelf: 'center', width: 3 * 96 }}>
        {keys.map((k) => {
          if (k === 'bio' && (!biometricIcon || !onBiometric)) return <View key={k} style={{ width: 96, height: 72 }} />;
          const label = k === 'del' ? t('pin.delete') : k === 'bio' ? t('pin.useBiometrics') : k;
          return (
            <Pressable
              key={k}
              accessibilityRole="button"
              accessibilityLabel={label}
              disabled={disabled}
              onPress={() => (k === 'bio' ? onBiometric?.() : press(k))}
              style={({ pressed }) => ({
                width: 96,
                height: 72,
                alignItems: 'center',
                justifyContent: 'center',
                borderRadius: 36,
                backgroundColor: pressed ? colors.surface2 : 'transparent',
                opacity: disabled ? 0.4 : 1,
              })}
            >
              {k === 'del' ? (
                <Ionicons name="backspace-outline" size={28} color={colors.text} />
              ) : k === 'bio' ? (
                <Ionicons name={biometricIcon === 'face' ? 'scan-outline' : 'finger-print'} size={30} color={colors.accent} />
              ) : (
                <Txt style={{ fontSize: 30, lineHeight: 36 }} weight="500" maxFontSizeMultiplier={1.2}>
                  {k}
                </Txt>
              )}
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}
