import { Platform, Switch, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { SECURITY } from '@/config';
import { DEMO_DEVICE } from '@/demo/device';
import { authenticateBiometric, setBiometricsEnabled } from '@/security/biometrics';
import { logSecurity, useSecurityLog, type SecurityEventKind } from '@/store/securityLog';
import { useSettings } from '@/store/settings';
import { Card, Divider, Donut, Glass, ListRow, Screen, Section, Segmented, Txt } from '@/ui/components';
import { Appear } from '@/ui/motion';
import { space, useTheme } from '@/ui/theme';
import { useBiometrics } from '@/ui/useBiometrics';
import { useLocale } from '@/ui/useLocale';

const EVENT_ICON: Record<SecurityEventKind, keyof typeof Ionicons.glyphMap> = {
  created: 'sparkles-outline',
  unlock_pin: 'keypad-outline',
  unlock_bio: 'finger-print',
  pin_failed: 'alert-circle-outline',
  pin_changed: 'refresh-outline',
  seed_viewed: 'eye-outline',
  bio_on: 'finger-print',
  bio_off: 'finger-print',
};

function Check({ ok, label }: { ok: boolean; label: string }) {
  const { colors } = useTheme();
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2) }}>
      <Ionicons name={ok ? 'checkmark-circle' : 'ellipse-outline'} size={17} color={ok ? colors.success : colors.textFaint} />
      <Txt variant="caption" color={ok ? 'text' : 'textMuted'} style={{ flexShrink: 1 }}>
        {label}
      </Txt>
    </View>
  );
}

export default function SecurityScreen() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const locale = useLocale();
  const s = useSettings();
  const bio = useBiometrics();
  const events = useSecurityLog((x) => x.events);

  const toggleBio = async (value: boolean) => {
    if (value) {
      const ok = await authenticateBiometric(t('biometrics.prompt'), t('common.cancel'));
      if (!ok) return;
    }
    await setBiometricsEnabled(value);
    logSecurity(value ? 'bio_on' : 'bio_off');
    bio.reload();
  };

  const checks = [
    { ok: true, label: t('security.checkPin') },
    { ok: bio.enabled, label: bio.support.available ? t('security.checkBio') : t('security.checkBioNA') },
    { ok: s.autoLockSec <= 60, label: t('security.checkAutoLock') },
    { ok: s.hideOnStart, label: t('security.checkHide') },
  ];
  const score = checks.filter((c) => c.ok).length / checks.length;
  const level = score >= 0.99 ? 'high' : score >= 0.5 ? 'medium' : 'low';
  const tone = level === 'high' ? colors.success : level === 'medium' ? colors.warning : colors.danger;
  const autoLockLabel = (sec: number) => (sec === 0 ? t('settings.lockNow') : t('settings.lockMin', { n: sec / 60 }));
  const platform = Platform.OS === 'ios' ? 'iOS' : Platform.OS === 'android' ? 'Android' : t('security.browser');
  const deviceName = DEMO_DEVICE ? t('security.demoPhone', { id: DEMO_DEVICE.toUpperCase() }) : t('security.thisDevice');

  return (
    <Screen back title={t('security.title')}>
      <View style={{ paddingTop: space(2) }}>
        <Appear>
          <Glass glow style={{ padding: space(5), flexDirection: 'row', alignItems: 'center', gap: space(5), marginBottom: space(5) }}>
            <Donut segments={[{ value: score, color: tone }, { value: 1 - score, color: 'transparent' }]} size={104} thickness={10} animateKey="security">
              <Ionicons name="shield-checkmark" size={34} color={tone} />
            </Donut>
            <View style={{ flex: 1, gap: space(2) }}>
              <Txt variant="caption" color="textMuted" weight="600" style={{ letterSpacing: 1, textTransform: 'uppercase' }}>
                {t('security.level')}
              </Txt>
              <Txt variant="h2" style={{ color: tone }}>
                {t(`security.level_${level}`)}
              </Txt>
              {checks.map((c) => (
                <Check key={c.label} ok={c.ok} label={c.label} />
              ))}
            </View>
          </Glass>
        </Appear>

        <Appear delay={80}>
          <Section title={t('security.login')}>
            {bio.support.available ? (
              <ListRow
                icon={bio.support.kind === 'face' ? 'scan-outline' : 'finger-print'}
                label={bio.support.kind === 'face' ? t('biometrics.face') : t('biometrics.finger')}
                chevron={false}
                right={<Switch value={bio.enabled} onValueChange={toggleBio} trackColor={{ true: colors.highlight, false: colors.surface3 }} thumbColor="#FFFFFF" accessibilityLabel={t('settings.biometrics')} />}
              />
            ) : (
              <ListRow icon="finger-print" label={t('settings.biometrics')} value={t('settings.biometricsUnavailable')} chevron={false} />
            )}
            <View style={{ paddingVertical: space(3), gap: space(2) }}>
              <Txt>{t('settings.autoLock')}</Txt>
              <Segmented options={SECURITY.autoLockOptions.map((v) => ({ value: v, label: autoLockLabel(v) }))} value={s.autoLockSec} onChange={s.setAutoLockSec} />
            </View>
            <ListRow icon="keypad-outline" label={t('settings.changePin')} onPress={() => router.push('/settings/pin')} />
          </Section>
        </Appear>

        <Appear delay={140}>
          <Section title={t('security.privacy')}>
            <ListRow
              icon="eye-off-outline"
              label={t('security.hideOnStart')}
              chevron={false}
              right={<Switch value={s.hideOnStart} onValueChange={s.setHideOnStart} trackColor={{ true: colors.highlight, false: colors.surface3 }} thumbColor="#FFFFFF" accessibilityLabel={t('security.hideOnStart')} />}
            />
            <ListRow icon="camera-outline" label={t('security.screenshots')} value={t('security.screenshotsValue')} chevron={false} />
          </Section>
        </Appear>

        <Appear delay={200}>
          <Section title={t('security.recovery')}>
            <ListRow icon="key-outline" label={t('settings.showSeed')} onPress={() => router.push('/settings/seed')} />
          </Section>
        </Appear>

        <Appear delay={260}>
          <Section title={t('security.devices')}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3) }}>
              <View style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
                <Ionicons name={Platform.OS === 'web' ? 'laptop-outline' : 'phone-portrait-outline'} size={18} color={colors.text} />
              </View>
              <View style={{ flex: 1, gap: 2 }}>
                <Txt weight="600">{deviceName}</Txt>
                <Txt variant="caption" color="textMuted">
                  {platform} · {t('security.activeNow')}
                </Txt>
              </View>
              <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: colors.success }} />
            </View>
          </Section>
        </Appear>

        <Appear delay={320}>
          <View style={{ gap: space(2), marginBottom: space(5) }}>
            <Txt variant="caption" color="textMuted" weight="600">
              {t('security.activity')}
            </Txt>
            <Card style={{ paddingVertical: space(1) }}>
              {events.length === 0 ? (
                <Txt color="textMuted" align="center" style={{ paddingVertical: space(5) }}>
                  {t('security.noActivity')}
                </Txt>
              ) : (
                events.slice(0, 10).map((e, i) => (
                  <View key={e.id}>
                    {i > 0 ? <Divider /> : null}
                    <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(3), paddingVertical: space(3) }}>
                      <View style={{ width: 38, height: 38, borderRadius: 19, backgroundColor: colors.surface3, alignItems: 'center', justifyContent: 'center' }}>
                        <Ionicons name={EVENT_ICON[e.kind]} size={17} color={e.kind === 'pin_failed' ? colors.danger : colors.text} />
                      </View>
                      <View style={{ flex: 1, gap: 2 }}>
                        <Txt weight="500" color={e.kind === 'pin_failed' ? 'danger' : 'text'}>
                          {t(`security.event_${e.kind}`)}
                        </Txt>
                        <Txt variant="caption" color="textMuted">
                          {new Date(e.ts).toLocaleString(locale, { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' })} · {deviceName}
                        </Txt>
                      </View>
                    </View>
                  </View>
                ))
              )}
            </Card>
          </View>
        </Appear>
      </View>
    </Screen>
  );
}
