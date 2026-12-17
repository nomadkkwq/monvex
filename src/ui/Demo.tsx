import { View } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { useTranslation } from 'react-i18next';
import { Button, Card, Screen, Txt } from './components';
import { Appear, SuccessMark } from './motion';
import { radius, space, useTheme } from './theme';

export function DemoBadge({ text, compact }: { text: string; compact?: boolean }) {
  const { colors } = useTheme();
  return (
    <View
      accessibilityRole="alert"
      style={{
        flexDirection: 'row',
        alignItems: 'center',
        justifyContent: 'center',
        gap: space(2),
        paddingVertical: compact ? space(1) : space(3),
        paddingHorizontal: space(3),
        borderRadius: compact ? radius.pill : radius.md,
        backgroundColor: colors.warning + '14',
        borderWidth: 1,
        borderColor: colors.warning + '55',
      }}
    >
      {compact ? null : <Ionicons name="flask-outline" size={20} color={colors.warning} />}
      <Txt weight="600" variant={compact ? 'caption' : 'body'} style={{ color: colors.warning, flexShrink: 1 }} align="center">
        {text}
      </Txt>
    </View>
  );
}

export function QuoteRow({ label, value }: { label: string; value: string }) {
  return (
    <View style={{ flexDirection: 'row', justifyContent: 'space-between', gap: space(3) }}>
      <Txt color="textMuted" style={{ flexShrink: 1 }}>
        {label}
      </Txt>
      <Txt weight="600" style={{ flexShrink: 1 }} align="right">
        {value}
      </Txt>
    </View>
  );
}

export function DemoSuccess({ title, summary, id, onDone, note }: { title: string; summary: string; id: string; onDone: () => void; note?: string }) {
  const { t } = useTranslation();
  const { colors } = useTheme();
  return (
    <Screen footer={<Button title={t('result.done')} onPress={onDone} />}>
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: space(4), paddingVertical: space(10) }}>
        <SuccessMark />
        <Appear delay={150} style={{ alignItems: 'center', gap: space(2) }}>
          <Txt variant="h1" align="center">
            {title}
          </Txt>
          <Txt color="textMuted" align="center">
            {summary}
          </Txt>
        </Appear>
        <Appear delay={300} style={{ alignSelf: 'stretch', gap: space(4) }}>
          <DemoBadge text={note ?? t('demo.successNote')} />
          <Card>
            <Txt variant="caption" color="textMuted">
              {t('demo.reference')}
            </Txt>
            <Txt variant="mono">{id}</Txt>
          </Card>
        </Appear>
      </View>
    </Screen>
  );
}
