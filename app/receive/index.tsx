import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { Screen } from '@/ui/components';
import { AssetPicker } from '@/ui/AssetPicker';

export default function ReceivePick() {
  const { t } = useTranslation();
  return (
    <Screen back title={t('receive.pickTitle')}>
      <AssetPicker mode="receive" onPick={(id) => router.push({ pathname: '/receive/[id]', params: { id } })} />
    </Screen>
  );
}
