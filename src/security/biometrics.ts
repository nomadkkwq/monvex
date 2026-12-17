import * as LocalAuthentication from 'expo-local-authentication';
import { KEYS, secureGet, secureSet } from './vault';

export type BiometricKind = 'face' | 'finger';
export type BiometricSupport = { available: boolean; kind: BiometricKind | null };

export async function getBiometricSupport(): Promise<BiometricSupport> {
  try {
    const [hardware, enrolled, types] = await Promise.all([
      LocalAuthentication.hasHardwareAsync(),
      LocalAuthentication.isEnrolledAsync(),
      LocalAuthentication.supportedAuthenticationTypesAsync(),
    ]);
    if (!hardware || !enrolled) return { available: false, kind: null };
    const face = types.includes(LocalAuthentication.AuthenticationType.FACIAL_RECOGNITION);
    return { available: true, kind: face ? 'face' : 'finger' };
  } catch {
    return { available: false, kind: null };
  }
}

export async function isBiometricsEnabled(): Promise<boolean> {
  return (await secureGet(KEYS.biometrics)) === '1';
}

export async function setBiometricsEnabled(enabled: boolean) {
  await secureSet(KEYS.biometrics, enabled ? '1' : '0');
}

export async function authenticateBiometric(promptMessage: string, cancelLabel: string): Promise<boolean> {
  try {
    const res = await LocalAuthentication.authenticateAsync({ promptMessage, cancelLabel, disableDeviceFallback: true });
    return res.success;
  } catch {
    return false;
  }
}
