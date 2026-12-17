import { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { getLockState, verifyPin } from '@/security/pin';
import { PinPad, Txt } from './components';
import { haptics } from './haptics';
import { logSecurity } from '@/store/securityLog';
import { space, useTheme } from './theme';
import { formatDuration, useCountdown } from './useCountdown';

type Props = {
  title: string;
  subtitle?: string;
  onSuccess: (pin: string) => void;
  biometricKind?: 'face' | 'finger' | null;
  onBiometric?: () => void;
};

export function PinVerify({ title, subtitle, onSuccess, biometricKind, onBiometric }: Props) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const [pin, setPin] = useState('');
  const [busy, setBusy] = useState(false);
  const [errorKey, setErrorKey] = useState(0);
  const [message, setMessage] = useState<string | null>(null);
  const [lockedUntil, setLockedUntil] = useState<number | null>(null);
  const left = useCountdown(lockedUntil);
  const mounted = useRef(true);

  useEffect(() => {
    mounted.current = true;
    getLockState().then((s) => mounted.current && setLockedUntil(s.lockedUntil));
    return () => {
      mounted.current = false;
    };
  }, []);

  useEffect(() => {
    if (lockedUntil && left === 0) {
      setLockedUntil(null);
      setMessage(null);
    }
  }, [left, lockedUntil]);

  useEffect(() => {
    if (pin.length !== SECURITY.pinLength || busy) return;
    setBusy(true);
    verifyPin(pin)
      .then((res) => {
        if (!mounted.current) return;
        if (res.ok) {
          haptics.success();
          onSuccess(pin);
          return;
        }
        haptics.error();
        logSecurity('pin_failed');
        setErrorKey((k) => k + 1);
        if (res.reason === 'locked' || res.lockedUntil) {
          setLockedUntil(res.lockedUntil);
          setMessage(null);
        } else {
          const nextLock = res.attempts < 5 ? 5 : 10;
          setMessage(t('pin.wrong', { n: Math.max(1, nextLock - res.attempts) }));
        }
      })
      .catch(() => setMessage(t('errors.generic')))
      .finally(() => {
        if (!mounted.current) return;
        setPin('');
        setBusy(false);
      });
  }, [pin]);

  const locked = !!lockedUntil && left > 0;

  return (
    <View style={{ flex: 1, justifyContent: 'space-between', paddingVertical: space(6) }}>
      <View style={{ alignItems: 'center', gap: space(2) }}>
        <Txt variant="h2" align="center">
          {title}
        </Txt>
        {subtitle ? (
          <Txt color="textMuted" align="center">
            {subtitle}
          </Txt>
        ) : null}
        <View style={{ minHeight: 44, justifyContent: 'center' }}>
          {busy ? (
            <ActivityIndicator color={colors.highlight} />
          ) : locked ? (
            <Txt color="danger" align="center" accessibilityLiveRegion="polite">
              {t('pin.locked', { time: formatDuration(left) })}
            </Txt>
          ) : message ? (
            <Txt color="danger" align="center" accessibilityLiveRegion="polite">
              {message}
            </Txt>
          ) : null}
        </View>
      </View>
      <PinPad
        value={pin}
        onChange={setPin}
        disabled={busy || locked}
        errorKey={errorKey}
        biometricIcon={biometricKind ?? null}
        onBiometric={onBiometric}
      />
    </View>
  );
}
