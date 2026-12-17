import { useState } from 'react';
import { Pressable, View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { IS_DEVICE_SIMULATOR } from '@/demo/device';
import { productionBlockers } from '@/env/environments';
import { APP_MODES, useAppMode, type AppMode } from '@/env/mode';
import { Banner, Button, Screen, Sheet, Txt } from '@/ui/components';
import { Appear } from '@/ui/motion';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';

const ICON: Record<AppMode, keyof typeof Ionicons.glyphMap> = {
  DEMO: 'flask-outline',
  TESTNET: 'construct-outline',
  PRODUCTION: 'lock-closed-outline',
};

function ModeCard({ mode, active, blocked, onPress }: { mode: AppMode; active: boolean; blocked: boolean; onPress: () => void }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  return (
    <Pressable
      accessibilityRole="radio"
      accessibilityState={{ checked: active, disabled: blocked }}
      disabled={blocked || active}
      onPress={onPress}
      style={{
        flexDirection: 'row',
        gap: space(3),
        padding: space(4),
        borderRadius: radius.lg,
        backgroundColor: colors.surface,
        borderWidth: 1.5,
        borderColor: active ? colors.text : colors.border,
        opacity: blocked ? 0.6 : 1,
      }}
    >
      <View style={{ width: 40, height: 40, borderRadius: radius.pill, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.surface2 }}>
        <Ionicons name={ICON[mode]} size={20} color={mode === 'DEMO' ? colors.warning : colors.text} />
      </View>
      <View style={{ flex: 1, gap: space(1) }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: space(2), flexWrap: 'wrap' }}>
          <Txt weight="700">{t(`mode.name.${mode}`)}</Txt>
          {active ? (
            <Txt variant="caption" weight="600" style={{ color: colors.success }}>
              {t('mode.current')}
            </Txt>
          ) : null}
          {blocked ? (
            <Txt variant="caption" weight="600" color="textMuted">
              {t('mode.blocked')}
            </Txt>
          ) : null}
        </View>
        <Txt variant="caption" color="textMuted">
          {t(`mode.desc.${mode}`)}
        </Txt>
      </View>
      <Ionicons name={active ? 'radio-button-on' : 'radio-button-off'} size={22} color={active ? colors.text : colors.textMuted} />
    </Pressable>
  );
}

export default function ModeScreen() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const mode = useAppMode((s) => s.mode);
  const setMode = useAppMode((s) => s.setMode);
  const blockers = productionBlockers();
  const [pending, setPending] = useState<AppMode | null>(null);
  const [busy, setBusy] = useState(false);

  const confirm = async () => {
    if (!pending) return;
    setBusy(true);
    const res = await setMode(pending);
    setBusy(false);
    setPending(null);
    if (res.ok) {
      haptics.success();
      router.replace('/(tabs)');
    }
  };

  return (
    <Screen back title={t('mode.title')}>
      <Txt color="textMuted" style={{ marginBottom: space(4) }}>
        {t('mode.subtitle')}
      </Txt>
      <View style={{ gap: space(3) }}>
        {APP_MODES.map((m, i) => (
          <Appear key={m} delay={i * 60}>
            <ModeCard mode={m} active={m === mode} blocked={m === 'PRODUCTION' && blockers.length > 0} onPress={() => setPending(m)} />
          </Appear>
        ))}
      </View>

      {blockers.length ? (
        <View style={{ marginTop: space(6), gap: space(2) }}>
          <Txt variant="caption" color="textMuted" weight="600">
            {t('mode.blockersTitle')}
          </Txt>
          {blockers.map((b) => (
            <View key={b} style={{ flexDirection: 'row', gap: space(2), alignItems: 'flex-start' }}>
              <Ionicons name="close-circle-outline" size={18} color={colors.danger} style={{ marginTop: 2 }} />
              <Txt style={{ flex: 1 }}>{t(`mode.blocker.${b}`)}</Txt>
            </View>
          ))}
        </View>
      ) : null}

      {IS_DEVICE_SIMULATOR ? (
        <View style={{ marginTop: space(5) }}>
          <Banner kind="info" text={t('mode.simulatorNote')} />
        </View>
      ) : null}

      <Sheet visible={pending !== null} onClose={() => setPending(null)} title={pending ? t('mode.confirmTitle', { mode: pending }) : ''}>
        <Txt color="textMuted">{t('mode.confirmText')}</Txt>
        <View style={{ gap: space(3), marginTop: space(4) }}>
          <Button title={t('mode.switch')} onPress={confirm} loading={busy} />
          <Button title={t('common.cancel')} variant="secondary" onPress={() => setPending(null)} />
        </View>
      </Sheet>
    </Screen>
  );
}
