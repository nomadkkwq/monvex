import type { ReactNode } from 'react';
import { View } from 'react-native';
import { space } from '../theme';
import { Card } from './Card';
import { Txt } from './Txt';

export function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <View style={{ gap: space(2), marginBottom: space(5) }}>
      <Txt variant="caption" color="textMuted" weight="600">
        {title}
      </Txt>
      <Card style={{ paddingVertical: space(1) }}>{children}</Card>
    </View>
  );
}
