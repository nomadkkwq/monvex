import { useCallback } from 'react';
import { Alert } from 'react-native';
import { useFocusEffect } from 'expo-router';
import * as ScreenCapture from 'expo-screen-capture';
import { useTranslation } from 'react-i18next';

export function useSecureScreen(key: string) {
  const { t } = useTranslation();
  useFocusEffect(
    useCallback(() => {
      ScreenCapture.preventScreenCaptureAsync(key).catch(() => {});
      let sub: { remove: () => void } | null = null;
      try {
        sub = ScreenCapture.addScreenshotListener(() => {
          Alert.alert(t('security.screenshotTitle'), t('security.screenshotText'));
        });
      } catch {
        sub = null;
      }
      return () => {
        sub?.remove();
        ScreenCapture.allowScreenCaptureAsync(key).catch(() => {});
      };
    }, [key, t]),
  );
}
