import 'react-native-get-random-values';
import { useEffect, useMemo, useState } from 'react';
import { View } from 'react-native';
import { Stack, router, useSegments } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { useFonts } from 'expo-font';
import { StatusBar } from 'expo-status-bar';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useTranslation } from 'react-i18next';
import { initI18n, syncRtlOnStartup } from '@/i18n';
import { hasSecureRandom } from '@/core/random';
import { useAutoLock } from '@/security/autolock';
import { hydrateLedger } from '@/demo/ledger';
import { useLedgerSync } from '@/demo/useLedgerSync';
import { useAppMode } from '@/env/mode';
import { hasWallet } from '@/security/vault';
import { useSession } from '@/store/session';
import { useSettings } from '@/store/settings';
import { useWallet } from '@/store/wallet';
import { AuthProvider } from '@/ui/AuthProvider';
import { Logo, ToastProvider, Txt } from '@/ui/components';
import { space, useTheme } from '@/ui/theme';

SplashScreen.preventAutoHideAsync().catch(() => {});

const queryClient = new QueryClient({
  defaultOptions: { queries: { retry: 1, refetchOnWindowFocus: false } },
});

useAppMode.subscribe((s, prev) => {
  if (s.mode !== prev.mode) queryClient.clear();
});

const ONBOARDING = new Set(['welcome', 'create', 'import', 'unlock']);
const PUBLIC = new Set(['welcome', 'create', 'import', 'pin', 'unlock']);

function useHydrated() {
  const [ready, setReady] = useState(() => useSettings.persist.hasHydrated() && useWallet.persist.hasHydrated());
  useEffect(() => {
    const check = () => setReady(useSettings.persist.hasHydrated() && useWallet.persist.hasHydrated());
    const a = useSettings.persist.onFinishHydration(check);
    const b = useWallet.persist.onFinishHydration(check);
    check();
    return () => {
      a();
      b();
    };
  }, []);
  return ready;
}

function RouteGuard() {
  const segments = useSegments();
  const walletExists = useSession((s) => s.walletExists);
  const unlocked = useSession((s) => s.unlocked);
  const first = segments[0] as string | undefined;

  useEffect(() => {
    if (walletExists === null || first === undefined) return;
    if (!walletExists && !PUBLIC.has(first)) router.replace('/welcome');
    else if (walletExists && !unlocked && first !== 'unlock') router.replace('/unlock');
    else if (walletExists && unlocked && ONBOARDING.has(first)) router.replace('/(tabs)');
  }, [walletExists, unlocked, first]);

  return null;
}

function PrivacyCover() {
  const { colors } = useTheme();
  return (
    <View
      accessibilityElementsHidden
      importantForAccessibility="no-hide-descendants"
      style={{ position: 'absolute', top: 0, bottom: 0, start: 0, end: 0, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center' }}
    >
      <Logo size={88} />
    </View>
  );
}

function FatalError({ text }: { text: string }) {
  const { colors } = useTheme();
  return (
    <View style={{ flex: 1, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center', padding: space(8), gap: space(4) }}>
      <Logo size={72} />
      <Txt align="center">{text}</Txt>
    </View>
  );
}

function AppShell() {
  const { t } = useTranslation();
  const { colors, isDark } = useTheme();
  const setWalletExists = useSession((s) => s.setWalletExists);
  const walletExists = useSession((s) => s.walletExists);
  const covered = useAutoLock(() => router.push('/unlock'));
  useLedgerSync();
  const secureRandom = useMemo(hasSecureRandom, []);

  useEffect(() => {
    hasWallet()
      .then(setWalletExists)
      .catch(() => setWalletExists(false))
      .finally(() => SplashScreen.hideAsync().catch(() => {}));
  }, [setWalletExists]);

  if (!secureRandom) return <FatalError text={t('errors.noSecureRandom')} />;

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <StatusBar style={isDark ? 'light' : 'dark'} />
      <Stack screenOptions={{ headerShown: false, contentStyle: { backgroundColor: colors.bg }, animation: 'slide_from_right' }}>
        <Stack.Screen name="unlock" options={{ gestureEnabled: false, animation: 'fade' }} />
        <Stack.Screen name="(tabs)" options={{ gestureEnabled: false, animation: 'fade' }} />
        <Stack.Screen name="send/result" options={{ gestureEnabled: false }} />
        <Stack.Screen name="scan" options={{ presentation: 'modal' }} />
      </Stack>
      {walletExists !== null ? <RouteGuard /> : null}
      {covered ? <PrivacyCover /> : null}
    </View>
  );
}

export default function RootLayout() {
  const hydrated = useHydrated();
  const language = useSettings((s) => s.language);
  const [i18nReady, setI18nReady] = useState(false);
  const [fontsLoaded, fontError] = useFonts({
    Inter_400Regular: require('../assets/fonts/Inter_400Regular.ttf'),
    Inter_500Medium: require('../assets/fonts/Inter_500Medium.ttf'),
    Inter_600SemiBold: require('../assets/fonts/Inter_600SemiBold.ttf'),
    Inter_700Bold: require('../assets/fonts/Inter_700Bold.ttf'),
  });

  useEffect(() => {
    if (!hydrated) return;
    if (useSettings.getState().hideOnStart && !useSettings.getState().hideBalances) useSettings.getState().toggleHideBalances();
    initI18n(useSettings.getState().language);
    setI18nReady(true);
    syncRtlOnStartup(useSettings.getState().language);
  }, [hydrated]);

  useEffect(() => {
    if (i18nReady) initI18n(language);
  }, [i18nReady, language]);

  const mode = useAppMode((s) => s.mode);
  const modeReady = useAppMode((s) => s.hydrated);
  const [ledgerReady, setLedgerReady] = useState(false);

  useEffect(() => {
    useAppMode.getState().hydrate();
    hydrateLedger().finally(() => setLedgerReady(true));
  }, []);

  if (!hydrated || !i18nReady || !modeReady || !ledgerReady || (!fontsLoaded && !fontError)) return null;

  return (
    <SafeAreaProvider>
      <QueryClientProvider client={queryClient}>
        <ToastProvider>
          <AuthProvider>
            <AppShell key={mode} />
          </AuthProvider>
        </ToastProvider>
      </QueryClientProvider>
    </SafeAreaProvider>
  );
}
