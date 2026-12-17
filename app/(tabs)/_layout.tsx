import { Tabs } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { usePendingTracker } from '@/services/history';
import { useActivityWatcher } from '@/services/watcher';
import { FONT, useTheme } from '@/ui/theme';

export default function TabsLayout() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  usePendingTracker();
  useActivityWatcher();
  return (
    <Tabs
      screenOptions={{
        headerShown: false,
        animation: 'shift',
        tabBarActiveTintColor: colors.text,
        tabBarInactiveTintColor: colors.textFaint,
        tabBarStyle: { backgroundColor: colors.bg, borderTopColor: colors.border, borderTopWidth: 1, height: 64, paddingTop: 6 },
        tabBarLabelStyle: { fontFamily: FONT.medium, fontSize: 11 },
        sceneStyle: { backgroundColor: colors.bg },
      }}
    >
      <Tabs.Screen name="index" options={{ title: t('tabs.wallet'), tabBarIcon: ({ color, size }) => <Ionicons name="wallet" color={color as string} size={size} /> }} />
      <Tabs.Screen name="history" options={{ title: t('tabs.history'), tabBarIcon: ({ color, size }) => <Ionicons name="time" color={color as string} size={size} /> }} />
      <Tabs.Screen name="analytics" options={{ title: t('tabs.analytics'), tabBarIcon: ({ color, size }) => <Ionicons name="pie-chart" color={color as string} size={size} /> }} />
      <Tabs.Screen name="settings" options={{ title: t('tabs.settings'), tabBarIcon: ({ color, size }) => <Ionicons name="settings" color={color as string} size={size} /> }} />
    </Tabs>
  );
}
