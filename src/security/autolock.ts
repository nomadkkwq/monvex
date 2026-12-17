import { useEffect, useRef, useState } from 'react';
import { AppState, Platform, type AppStateStatus } from 'react-native';
import * as ScreenCapture from 'expo-screen-capture';
import { useSession } from '@/store/session';
import { useSettings } from '@/store/settings';

export function shouldLock(backgroundAt: number | null, now: number, autoLockSec: number) {
  if (backgroundAt === null) return false;
  return now - backgroundAt >= autoLockSec * 1000;
}

export function useAutoLock(onLocked: () => void) {
  const [covered, setCovered] = useState(false);
  const backgroundAt = useRef<number | null>(null);
  const onLockedRef = useRef(onLocked);
  onLockedRef.current = onLocked;

  useEffect(() => {
    if (Platform.OS === 'ios') ScreenCapture.enableAppSwitcherProtectionAsync(0.8).catch(() => {});
    const sub = AppState.addEventListener('change', (state: AppStateStatus) => {
      if (state === 'active') {
        setCovered(false);
        const { unlocked, lock } = useSession.getState();
        if (unlocked && shouldLock(backgroundAt.current, Date.now(), useSettings.getState().autoLockSec)) {
          onLockedRef.current();
          lock();
        }
        backgroundAt.current = null;
        return;
      }
      setCovered(true);
      if (state === 'background' && backgroundAt.current === null) backgroundAt.current = Date.now();
    });
    return () => sub.remove();
  }, []);

  return covered;
}
