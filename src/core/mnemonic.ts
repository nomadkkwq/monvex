import { generateMnemonic, validateMnemonic } from '@scure/bip39';
import { wordlist } from '@scure/bip39/wordlists/english.js';
import { assertSecureRandom, randomInt, shuffle } from './random';

export type MnemonicCheck =
  | { ok: true; words: string[] }
  | { ok: false; error: 'empty' | 'count' | 'checksum'; words: string[] }
  | { ok: false; error: 'word'; index: number; words: string[] };

const WORDSET = new Set(wordlist);

export function createMnemonic(): string {
  assertSecureRandom();
  return generateMnemonic(wordlist, 256);
}

export function splitWords(input: string): string[] {
  return input
    .normalize('NFKD')
    .toLowerCase()
    .split(/[\s,;]+/u)
    .map((w) => w.trim())
    .filter(Boolean);
}

export const normalizeMnemonic = (input: string) => splitWords(input).join(' ');

export const isBip39Word = (w: string) => WORDSET.has(w);

export function checkMnemonic(input: string): MnemonicCheck {
  const words = splitWords(input);
  if (words.length === 0) return { ok: false, error: 'empty', words };
  if (words.length !== 12 && words.length !== 24) return { ok: false, error: 'count', words };
  const bad = words.findIndex((w) => !WORDSET.has(w));
  if (bad >= 0) return { ok: false, error: 'word', index: bad, words };
  if (!validateMnemonic(words.join(' '), wordlist)) return { ok: false, error: 'checksum', words };
  return { ok: true, words };
}

export function suggestWords(prefix: string, limit = 4): string[] {
  const p = prefix.trim().toLowerCase();
  if (p.length < 2 || WORDSET.has(p)) return [];
  const out: string[] = [];
  for (const w of wordlist) {
    if (w.startsWith(p)) {
      out.push(w);
      if (out.length >= limit) break;
    }
  }
  return out;
}

export type VerifyQuestion = { index: number; options: string[]; answer: string };

export function buildVerifyQuestions(words: string[], count = 3): VerifyQuestion[] {
  const indices = shuffle(words.map((_, i) => i)).slice(0, count).sort((a, b) => a - b);
  return indices.map((index) => {
    const answer = words[index];
    const decoys = new Set<string>();
    while (decoys.size < 2) {
      const w = wordlist[randomInt(wordlist.length)];
      if (w !== answer && !words.includes(w)) decoys.add(w);
    }
    return { index, answer, options: shuffle([answer, ...decoys]) };
  });
}

export { wordlist };
