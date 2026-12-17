import { useCallback, useEffect, useRef, useState } from 'react';
import { View } from 'react-native';
import { Redirect, router, useFocusEffect } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { onboardingDraft } from '@/security/draft';
import { Banner, Button, Screen, SeedGrid, Txt } from '@/ui/components';
import { space } from '@/ui/theme';
import { useSecureScreen } from '@/ui/useSecureScreen';

export default function CreateSeed() {
  const { t } = useTranslation();
  useSecureScreen('create-seed');
  const [words, setWords] = useState<string[] | null>(() => onboardingDraft.peekWords());
  const [hidden, setHidden] = useState(true);
  const [regenerated, setRegenerated] = useState(() => onboardingDraft.wasRegenerated());
  const shown = useRef(words?.join(' ') ?? null);

  useFocusEffect(
    useCallback(() => {
      const next = onboardingDraft.peekWords();
      const key = next?.join(' ') ?? null;
      if (key !== shown.current) {
        shown.current = key;
        setWords(next);
        setHidden(true);
      }
      setRegenerated(onboardingDraft.wasRegenerated());
    }, []),
  );

  useEffect(() => () => setWords(null), []);

  if (!words) return <Redirect href="/welcome" />;

  return (
    <Screen key={words.slice(0, 3).join('-')} back title={t('seed.title')} footer={<Button title={t('seed.done')} disabled={hidden} onPress={() => router.push('/create/verify')} />}>
      <View style={{ gap: space(5), paddingTop: space(2) }}>
        {regenerated ? <Banner kind="warning" text={t('seed.regenerated')} /> : null}
        <Txt color="textMuted">{t('seed.instructions')}</Txt>
        <SeedGrid
          words={words}
          hidden={hidden}
          onReveal={() => {
            setHidden(false);
            onboardingDraft.clearRegenerated();
          }}
        />
        <Banner kind="warning" text={t('seed.noPhoto')} />
      </View>
    </Screen>
  );
}
