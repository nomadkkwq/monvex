import type { ReactNode } from 'react';
import { KeyboardAvoidingView, Platform, RefreshControl, ScrollView, View, type ViewStyle } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { space, useTheme } from '../theme';
import { TestnetBanner } from './TestnetBanner';
import { IconButton } from './IconButton';
import { Txt } from './Txt';

type Props = {
  children: ReactNode;
  title?: string;
  back?: boolean | (() => void);
  right?: ReactNode;
  scroll?: boolean;
  padded?: boolean;
  footer?: ReactNode;
  refreshing?: boolean;
  onRefresh?: () => void;
  contentStyle?: ViewStyle;
  tabs?: boolean;
};

export function Header({ title, back, right }: Pick<Props, 'title' | 'back' | 'right'>) {
  const { t } = useTranslation();
  if (!title && !back && !right) return null;
  const onBack = typeof back === 'function' ? back : () => (router.canGoBack() ? router.back() : router.replace('/'));
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', minHeight: 52, paddingHorizontal: space(3) }}>
      <View style={{ width: 44, alignItems: 'flex-start' }}>
        {back ? <IconButton name="chevron-back" label={t('common.back')} onPress={onBack} mirrorRtl size={26} /> : null}
      </View>
      <Txt variant="h2" numberOfLines={1} align="center" style={{ flex: 1 }} accessibilityRole="header">
        {title ?? ''}
      </Txt>
      <View style={{ minWidth: 44, alignItems: 'flex-end' }}>{right}</View>
    </View>
  );
}

export function Screen({ children, title, back, right, scroll = true, padded = true, footer, refreshing, onRefresh, contentStyle, tabs }: Props) {
  const { colors } = useTheme();
  const pad: ViewStyle = padded ? { paddingHorizontal: space(5) } : {};
  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <SafeAreaView edges={tabs ? ['top'] : ['top', 'bottom']} style={{ flex: 1 }}>
        <TestnetBanner />
        <Header title={title} back={back} right={right} />
        <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
          {scroll ? (
            <ScrollView
              keyboardShouldPersistTaps="handled"
              contentContainerStyle={[{ paddingBottom: space(8), flexGrow: 1 }, pad, contentStyle]}
              refreshControl={
                onRefresh ? <RefreshControl refreshing={!!refreshing} onRefresh={onRefresh} tintColor={colors.textMuted} /> : undefined
              }
            >
              {children}
            </ScrollView>
          ) : (
            <View style={[{ flex: 1 }, pad, contentStyle]}>{children}</View>
          )}
          {footer ? <View style={[{ paddingTop: space(3), paddingBottom: space(3) }, pad]}>{footer}</View> : null}
        </KeyboardAvoidingView>
      </SafeAreaView>
    </View>
  );
}
