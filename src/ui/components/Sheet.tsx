import type { ReactNode } from 'react';
import { KeyboardAvoidingView, Modal, Platform, Pressable, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { radius, space, useTheme } from '../theme';
import { Txt } from './Txt';

type Props = { visible: boolean; onClose: () => void; title?: string; children: ReactNode; dismissable?: boolean };

export function Sheet({ visible, onClose, title, children, dismissable = true }: Props) {
  const { colors } = useTheme();
  const insets = useSafeAreaInsets();
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={() => {
        if (dismissable) onClose();
      }} statusBarTranslucent>
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <Pressable style={{ flex: 1, backgroundColor: colors.overlay }} onPress={() => dismissable && onClose()} accessibilityLabel="close" />
        <View
          style={{
            backgroundColor: colors.surface,
            borderTopLeftRadius: radius.lg,
            borderTopRightRadius: radius.lg,
            borderWidth: 1,
            borderBottomWidth: 0,
            borderColor: colors.borderStrong,
            paddingHorizontal: space(5),
            paddingTop: space(3),
            paddingBottom: Math.max(insets.bottom, space(5)),
            maxHeight: '92%',
          }}
        >
          <View style={{ alignSelf: 'center', width: 40, height: 4, borderRadius: 2, backgroundColor: colors.borderStrong, marginBottom: space(4) }} />
          {title ? (
            <Txt variant="h2" style={{ marginBottom: space(4) }} accessibilityRole="header">
              {title}
            </Txt>
          ) : null}
          {children}
        </View>
      </KeyboardAvoidingView>
    </Modal>
  );
}
