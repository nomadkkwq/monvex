import { Redirect } from 'expo-router';
import { View } from 'react-native';
import { useSession } from '@/store/session';
import { useTheme } from '@/ui/theme';

export default function Index() {
  const { colors } = useTheme();
  const walletExists = useSession((s) => s.walletExists);
  const unlocked = useSession((s) => s.unlocked);
  if (walletExists === null) return <View style={{ flex: 1, backgroundColor: colors.bg }} />;
  if (!walletExists) return <Redirect href="/welcome" />;
  return <Redirect href={unlocked ? '/(tabs)' : '/unlock'} />;
}
