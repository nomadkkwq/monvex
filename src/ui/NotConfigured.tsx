import { View } from 'react-native';
import { router } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { REQUIRES_LICENSED_PARTNER, integrationStatus, type IntegrationId } from '@/integrations';
import { Button, Card, Screen, Txt } from './components';
import { Appear } from './motion';
import { radius, space, useTheme } from './theme';

export function NotConfigured({ integration, title }: { integration: IntegrationId; title: string }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  const partner = REQUIRES_LICENSED_PARTNER.has(integration);
  return (
    <Screen back title={title}>
      <Appear>
        <Card style={{ alignItems: 'center', gap: space(3), paddingVertical: space(8) }}>
          <View style={{ width: 64, height: 64, borderRadius: radius.pill, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.surface2 }}>
            <Ionicons name="link-outline" size={28} color={colors.textMuted} />
          </View>
          <View style={{ paddingVertical: space(1), paddingHorizontal: space(3), borderRadius: radius.pill, borderWidth: 1, borderColor: colors.border }}>
            <Txt variant="caption" weight="600" color="textMuted">
              {integrationStatus(integration)}
            </Txt>
          </View>
          <Txt variant="h2" align="center">
            {t('integrations.notConfiguredTitle')}
          </Txt>
          <Txt color="textMuted" align="center">
            {partner ? t('integrations.needsPartner') : t('integrations.needsSetup')}
          </Txt>
          <Txt variant="caption" color="textMuted" align="center">
            {t(`integrations.name.${integration}`)}
          </Txt>
        </Card>
      </Appear>
      <View style={{ gap: space(3), marginTop: space(4) }}>
        <Button title={t('integrations.openModes')} icon="options-outline" variant="secondary" onPress={() => router.push('/settings/mode')} />
        <Button title={t('common.back')} onPress={() => (router.canGoBack() ? router.back() : router.replace('/(tabs)'))} />
      </View>
    </Screen>
  );
}
