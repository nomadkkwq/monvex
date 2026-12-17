import { createContext, useCallback, useContext, useRef, useState, type ReactNode } from 'react';
import { View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import Animated, { FadeInDown, FadeOutDown } from 'react-native-reanimated';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

const ToastContext = createContext<(message: string) => void>(() => {});

export function ToastProvider({ children }: { children: ReactNode }) {
  const { colors } = useTheme();
  const insets = useSafeAreaInsets();
  const [toast, setToast] = useState<{ id: number; text: string } | null>(null);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const seq = useRef(0);

  const show = useCallback((text: string) => {
    if (timer.current) clearTimeout(timer.current);
    seq.current += 1;
    setToast({ id: seq.current, text });
    timer.current = setTimeout(() => setToast(null), 2400);
  }, []);

  return (
    <ToastContext.Provider value={show}>
      {children}
      <View pointerEvents="none" style={{ position: 'absolute', start: 0, end: 0, bottom: insets.bottom + 90, alignItems: 'center' }}>
        {toast ? (
          <Animated.View
            key={toast.id}
            entering={FadeInDown.springify().damping(16)}
            exiting={FadeOutDown.duration(220)}
            accessibilityLiveRegion="polite"
            style={{
              backgroundColor: colors.surface3,
              borderRadius: radius.pill,
              paddingVertical: space(3),
              paddingStart: space(3),
              paddingEnd: space(5),
              borderWidth: 1,
              borderColor: colors.borderStrong,
              flexDirection: 'row',
              alignItems: 'center',
              gap: space(2),
              maxWidth: 340,
              shadowColor: '#000',
              shadowOpacity: 0.35,
              shadowRadius: 18,
              shadowOffset: { width: 0, height: 8 },
            }}
          >
            <View style={{ width: 22, height: 22, borderRadius: 11, backgroundColor: colors.highlight, alignItems: 'center', justifyContent: 'center' }}>
              <Ionicons name="notifications" size={12} color="#FFFFFF" />
            </View>
            <Txt weight="600">{toast.text}</Txt>
          </Animated.View>
        ) : null}
      </View>
    </ToastContext.Provider>
  );
}

export const useToast = () => useContext(ToastContext);
