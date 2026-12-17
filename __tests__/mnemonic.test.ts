import { buildVerifyQuestions, checkMnemonic, createMnemonic, normalizeMnemonic, suggestWords } from '@/core/mnemonic';

describe('mnemonic', () => {
  test('creates 24 valid words', () => {
    const m = createMnemonic();
    expect(m.split(' ')).toHaveLength(24);
    expect(checkMnemonic(m).ok).toBe(true);
  });

  test('two mnemonics differ', () => expect(createMnemonic()).not.toBe(createMnemonic()));

  test('normalizes pasted text', () => {
    expect(normalizeMnemonic('  Abandon\nABANDON   abandon\tabout ')).toBe('abandon abandon abandon about');
  });

  test('detects wrong count, unknown word, bad checksum', () => {
    expect(checkMnemonic('abandon abandon')).toMatchObject({ ok: false, error: 'count' });
    expect(checkMnemonic('abandon abandon abandon abandon qwerty abandon abandon abandon abandon abandon abandon about')).toMatchObject({ ok: false, error: 'word', index: 4 });
    expect(checkMnemonic('about abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon')).toMatchObject({ ok: false, error: 'checksum' });
    expect(checkMnemonic('abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about')).toMatchObject({ ok: true });
  });

  test('accepts 24 words', () => {
    const p = Array(23).fill('abandon').join(' ') + ' art';
    expect(checkMnemonic(p).ok).toBe(true);
  });

  test('suggestions', () => {
    expect(suggestWords('aba')).toEqual(['abandon']);
    expect(suggestWords('a')).toEqual([]);
  });

  test('verify questions have the answer among 3 unique options', () => {
    const words = createMnemonic().split(' ');
    const qs = buildVerifyQuestions(words);
    expect(qs).toHaveLength(3);
    for (const q of qs) {
      expect(q.options).toHaveLength(3);
      expect(new Set(q.options).size).toBe(3);
      expect(q.options).toContain(words[q.index]);
    }
  });
});
