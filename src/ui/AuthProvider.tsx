import { createContext, useCallback, useContext, useRef, useState, type ReactNode } from 'react';
import { Modal, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { useTranslation } from 'react-i18next';
import { authenticateBiometric, getBiometricSupport, isBiometricsEnabled } from '@/security/biometrics';
import { Button, TestnetBanner } from './components';
import { PinVerify } from './PinVerify';
import { space, useTheme } from './theme';

type AuthRequest = { reason: string; allowBiometrics?: boolean };
type Authorize = (req: AuthRequest) => Promise<boolean>;

const AuthContext = createContext<Authorize>(async () => false);

export function AuthProvider({ children }: { children: ReactNode }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [request, setRequest] = useState<AuthRequest | null>(null);
  const resolver = useRef<((ok: boolean) => void) | null>(null);

  const finish = (ok: boolean) => {
    resolver.current?.(ok);
    resolver.current = null;
    setRequest(null);
  };

  const authorize = useCallback<Authorize>(
    async (req) => {
      if (req.allowBiometrics !== false && (await isBiometricsEnabled()) && (await getBiometricSupport()).available) {
        if (await authenticateBiometric(req.reason, t('common.usePin'))) return true;
      }
      return new Promise<boolean>((resolve) => {
        resolver.current = resolve;
        setRequest(req);
      });
    },
    [t],
  );

  return (
    <AuthContext.Provider value={authorize}>
      {children}
      <Modal visible={!!request} animationType="slide" onRequestClose={() => finish(false)} presentationStyle="fullScreen">
        <View style={{ flex: 1, backgroundColor: colors.bg }}>
          <SafeAreaView style={{ flex: 1 }}>
            <TestnetBanner />
            <View style={{ flex: 1, paddingHorizontal: space(5) }}>
              {request ? <PinVerify title={t('pin.enterTitle')} subtitle={request.reason} onSuccess={() => finish(true)} /> : null}
              <Button title={t('common.cancel')} variant="ghost" onPress={() => finish(false)} />
            </View>
          </SafeAreaView>
        </View>
      </Modal>
    </AuthContext.Provider>
  );
}

export const useAuthorize = () => useContext(AuthContext);
