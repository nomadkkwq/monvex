import { useEffect, useMemo, useState } from 'react';
import { Pressable, View } from 'react-native';
import { Redirect, router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { buildVerifyQuestions, createMnemonic } from '@/core/mnemonic';
import { onboardingDraft } from '@/security/draft';
import { Banner, Button, Screen, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { useSecureScreen } from '@/ui/useSecureScreen';

export default function CreateVerify() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  useSecureScreen('create-verify');
  const questions = useMemo(() => {
    const words = onboardingDraft.peekWords();
    return words ? buildVerifyQuestions(words, 4) : null;
  }, []);
  const [answers, setAnswers] = useState<Record<number, string>>({});
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    if (!failed) return;
    const timer = setTimeout(() => {
      onboardingDraft.setMnemonic(createMnemonic(), true);
      router.back();
    }, 1800);
    return () => clearTimeout(timer);
  }, [failed]);

  if (!questions) return <Redirect href="/welcome" />;

  const select = (qi: number, option: string) => {
    if (failed || answers[qi] !== undefined) return;
    setAnswers((a) => ({ ...a, [qi]: option }));
    if (option !== questions[qi].answer) {
      haptics.error();
      setFailed(true);
    } else {
      haptics.tap();
    }
  };

  const done = !failed && questions.every((q, i) => answers[i] === q.answer);

  return (
    <Screen back title={t('verify.title')} footer={<Button title={t('common.continue')} disabled={!done} onPress={() => router.push('/pin/set')} />}>
      <View style={{ gap: space(6), paddingTop: space(2) }}>
        <Txt color="textMuted">{t('verify.subtitle')}</Txt>
        {questions.map((q, qi) => (
          <View key={q.index} style={{ gap: space(3) }}>
            <Txt weight="600">{t('verify.wordN', { n: q.index + 1 })}</Txt>
            <View style={{ flexDirection: 'row', gap: space(2) }}>
              {q.options.map((o) => {
                const picked = answers[qi] === o;
                const bad = picked && o !== q.answer;
                const good = picked && o === q.answer;
                return (
                  <Pressable
                    key={o}
                    accessibilityRole="button"
                    accessibilityState={{ selected: picked, disabled: failed || answers[qi] !== undefined }}
                    disabled={failed || answers[qi] !== undefined}
                    onPress={() => select(qi, o)}
                    style={{
                      flex: 1,
                      minHeight: 52,
                      alignItems: 'center',
                      justifyContent: 'center',
                      borderRadius: radius.md,
                      borderWidth: 2,
                      borderColor: bad ? colors.danger : good ? colors.success : 'transparent',
                      backgroundColor: bad ? colors.danger + '22' : colors.surface2,
                    }}
                  >
                    <Txt weight="600">{o}</Txt>
                  </Pressable>
                );
              })}
            </View>
          </View>
        ))}
        {failed ? <Banner kind="error" text={t('verify.wrongRestart')} /> : null}
      </View>
    </Screen>
  );
}
