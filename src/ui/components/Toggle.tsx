import { Platform, Switch, View, type SwitchProps } from 'react-native';

export function Toggle(props: SwitchProps) {
  if (Platform.OS !== 'web') return <Switch {...props} />;
  return (
    <View style={{ direction: 'ltr' }}>
      <Switch {...props} />
    </View>
  );
}
