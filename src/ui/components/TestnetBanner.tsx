import { View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { DEMO_LEDGER } from '@/demo/device';
import { radius, useTheme } from '../theme';
import { Txt } from './Txt';

export function TestnetBanner() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  return (
    <View accessibilityRole="header" style={{ alignItems: 'center', paddingTop: 6, paddingBottom: 2 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, backgroundColor: colors.warning + '1A', borderRadius: radius.pill, paddingVertical: 3, paddingHorizontal: 10, borderWidth: 1, borderColor: colors.warning + '33' }}>
        <View style={{ width: 6, height: 6, borderRadius: 3, backgroundColor: colors.warning }} />
        <Txt variant="caption" weight="600" style={{ color: colors.warning, letterSpacing: 0.6, fontSize: 10.5 }}>
          {DEMO_LEDGER ? t('demo.banner') : t('common.testnetBanner')}
        </Txt>
      </View>
    </View>
  );
}
