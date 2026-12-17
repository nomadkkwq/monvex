import { router, useLocalSearchParams } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { Screen } from '@/ui/components';
import { AssetPicker } from '@/ui/AssetPicker';

export default function SendPick() {
  const { t } = useTranslation();
  const { to } = useLocalSearchParams<{ to?: string }>();
  return (
    <Screen back title={t('send.pickTitle')}>
      <AssetPicker mode="send" onPick={(id) => router.push({ pathname: '/send/[id]', params: to ? { id, to, fromQr: '1' } : { id } })} />
    </Screen>
  );
}
