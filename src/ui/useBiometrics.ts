import { useCallback, useEffect, useState } from 'react';
import { getBiometricSupport, isBiometricsEnabled, type BiometricSupport } from '@/security/biometrics';

export function useBiometrics() {
  const [support, setSupport] = useState<BiometricSupport>({ available: false, kind: null });
  const [enabled, setEnabled] = useState(false);
  const [ready, setReady] = useState(false);
  const reload = useCallback(async () => {
    const [s, e] = await Promise.all([getBiometricSupport(), isBiometricsEnabled()]);
    setSupport(s);
    setEnabled(e && s.available);
    setReady(true);
  }, []);
  useEffect(() => {
    reload();
  }, [reload]);
  return { support, enabled, ready, reload };
}
