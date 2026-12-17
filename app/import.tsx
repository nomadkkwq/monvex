import { useEffect, useMemo, useRef, useState } from 'react';
import { Pressable, TextInput, View, type TextInputInstance } from 'react-native';
import { router } from 'expo-router';
import { useTranslation } from 'react-i18next';
import { checkMnemonic, isBip39Word, splitWords, suggestWords } from '@/core/mnemonic';
import { onboardingDraft } from '@/security/draft';
import { Banner, Button, Field, Screen, Segmented, Txt } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { radius, space, useTheme } from '@/ui/theme';
import { useSecureScreen } from '@/ui/useSecureScreen';

const secureInput = {
  autoCorrect: false,
  autoCapitalize: 'none',
  spellCheck: false,
  textContentType: 'none',
  importantForAutofill: 'no',
  autoComplete: 'off',
  keyboardType: 'visible-password',
  contextMenuHidden: false,
} as const;

export default function ImportWallet() {
  const { t } = useTranslation();
  const { colors } = useTheme();
  useSecureScreen('import');
  const [mode, setMode] = useState<'text' | 'cells'>('text');
  const [count, setCount] = useState<12 | 24>(12);
  const [text, setText] = useState('');
  const [cells, setCells] = useState<string[]>(Array(24).fill(''));
  const [focused, setFocused] = useState<number | null>(null);
  const [error, setError] = useState<string | null>(null);
  const refs = useRef<(TextInputInstance | null)[]>([]);

  useEffect(
    () => () => {
      setText('');
      setCells(Array(24).fill(''));
    },
    [],
  );

  const words = mode === 'text' ? splitWords(text) : cells.slice(0, count).map((c) => c.trim().toLowerCase());

  const fillFromPaste = (value: string, start: number) => {
    const parts = splitWords(value);
    if (parts.length <= 1) {
      setCells((c) => c.map((x, i) => (i === start ? value.replace(/\s/g, '').toLowerCase() : x)));
      return;
    }
    if (parts.length === 24) setCount(24);
    setCells((c) => {
      const next = [...c];
      parts.slice(0, 24 - start).forEach((p, i) => (next[start + i] = p));
      return next;
    });
  };

  const suggestions = useMemo(() => (focused !== null && mode === 'cells' ? suggestWords(cells[focused] ?? '') : mode === 'text' ? suggestWords(text.endsWith(' ') ? '' : (splitWords(text).pop() ?? '')) : []), [focused, cells, text, mode]);

  const applySuggestion = (w: string) => {
    haptics.tap();
    if (mode === 'cells' && focused !== null) {
      setCells((c) => c.map((x, i) => (i === focused ? w : x)));
      if (focused + 1 < count) refs.current[focused + 1]?.focus();
    } else {
      const parts = splitWords(text);
      parts[parts.length - 1] = w;
      setText(parts.join(' ') + ' ');
    }
  };

  const submit = () => {
    const res = checkMnemonic(words.join(' '));
    if (!res.ok) {
      haptics.error();
      if (res.error === 'word') setError(t('import.errorWord', { n: res.index + 1 }));
      else if (res.error === 'count' || res.error === 'empty') setError(t('import.errorCount', { n: res.words.length }));
      else setError(t('import.errorChecksum'));
      return;
    }
    setError(null);
    onboardingDraft.setMnemonic(res.words.join(' '));
    setText('');
    setCells(Array(24).fill(''));
    router.push('/pin/set');
  };

  return (
    <Screen back title={t('import.title')} footer={<Button title={t('common.continue')} disabled={words.filter(Boolean).length < 12} onPress={submit} />}>
      <View style={{ gap: space(4), paddingTop: space(2) }}>
        <Txt color="textMuted">{t('import.subtitle')}</Txt>
        <Segmented
          options={[
            { value: 'text', label: t('import.modeText') },
            { value: 'cells', label: t('import.modeCells') },
          ]}
          value={mode}
          onChange={(m) => {
            setMode(m);
            setError(null);
          }}
        />
        {mode === 'cells' ? (
          <Segmented
            options={[
              { value: 12, label: t('import.words12') },
              { value: 24, label: t('import.words24') },
            ]}
            value={count}
            onChange={setCount}
          />
        ) : null}
        {mode === 'text' ? (
          <Field
            {...secureInput}
            multiline
            value={text}
            onChangeText={(v) => {
              setText(v);
              setError(null);
            }}
            placeholder={t('import.placeholder')}
            style={{ minHeight: 140, textAlignVertical: 'top' }}
            error={error}
          />
        ) : (
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: space(2), direction: 'ltr' }}>
            {cells.slice(0, count).map((c, i) => {
              const invalid = c.length > 0 && focused !== i && !isBip39Word(c.trim().toLowerCase());
              return (
                <View
                  key={i}
                  style={{
                    width: '48.5%',
                    flexDirection: 'row',
                    alignItems: 'center',
                    backgroundColor: colors.surface2,
                    borderRadius: radius.sm,
                    paddingHorizontal: space(3),
                    borderWidth: 1,
                    borderColor: invalid ? colors.danger : focused === i ? colors.accent : 'transparent',
                  }}
                >
                  <Txt variant="caption" color="textMuted" style={{ width: 24 }}>
                    {i + 1}.
                  </Txt>
                  <TextInput
                    ref={(r) => {
                      refs.current[i] = r;
                    }}
                    {...secureInput}
                    accessibilityLabel={t('import.wordN', { n: i + 1 })}
                    value={c}
                    onFocus={() => setFocused(i)}
                    onBlur={() => setFocused((f) => (f === i ? null : f))}
                    onChangeText={(v) => {
                      setError(null);
                      fillFromPaste(v, i);
                    }}
                    returnKeyType={i + 1 < count ? 'next' : 'done'}
                    onSubmitEditing={() => refs.current[i + 1]?.focus()}
                    submitBehavior={i + 1 >= count ? 'blurAndSubmit' : 'submit'}
                    style={{ flex: 1, color: colors.text, fontSize: 15, paddingVertical: space(3) }}
                  />
                </View>
              );
            })}
          </View>
        )}
        {suggestions.length ? (
          <View style={{ flexDirection: 'row', gap: space(2), flexWrap: 'wrap' }}>
            {suggestions.map((s) => (
              <Pressable
                key={s}
                accessibilityRole="button"
                onPress={() => applySuggestion(s)}
                style={{ paddingHorizontal: space(3), paddingVertical: space(2), borderRadius: radius.pill, backgroundColor: colors.surface }}
              >
                <Txt variant="caption" weight="600">
                  {s}
                </Txt>
              </Pressable>
            ))}
          </View>
        ) : null}
        {mode === 'cells' && error ? <Banner kind="error" text={error} /> : null}
      </View>
    </Screen>
  );
}
