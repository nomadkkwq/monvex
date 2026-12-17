import fs from 'fs';
import path from 'path';
import ru from '@/i18n/ru.json';
import en from '@/i18n/en.json';
import zh from '@/i18n/zh.json';
import ar from '@/i18n/ar.json';

type Dict = { [k: string]: string | Dict };
const flat = (d: Dict, prefix = ''): Record<string, string> =>
  Object.entries(d).reduce<Record<string, string>>((acc, [k, v]) => {
    const key = prefix ? `${prefix}.${k}` : k;
    return typeof v === 'string' ? { ...acc, [key]: v } : { ...acc, ...flat(v, key) };
  }, {});

const langs = { ru: flat(ru), en: flat(en), zh: flat(zh), ar: flat(ar) };
const vars = (s: string) => [...s.matchAll(/{{(\w+)}}/g)].map((m) => m[1]).sort().join(',');

function sources(dir: string): string[] {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = path.join(dir, e.name);
    return e.isDirectory() ? sources(p) : /\.tsx?$/.test(e.name) ? [p] : [];
  });
}

describe('translations', () => {
  test('all languages have the same keys and placeholders', () => {
    const keys = Object.keys(langs.ru).sort();
    for (const [lang, dict] of Object.entries(langs)) {
      expect({ lang, keys: Object.keys(dict).sort() }).toEqual({ lang, keys });
      for (const k of keys) expect({ lang, k, vars: vars(dict[k]) }).toEqual({ lang, k, vars: vars(langs.ru[k]) });
    }
  });

  test('every key used in code exists', () => {
    const root = path.resolve(__dirname, '..');
    const files = [...sources(path.join(root, 'app')), ...sources(path.join(root, 'src'))];
    const used = new Set<string>();
    for (const f of files) for (const m of fs.readFileSync(f, 'utf8').matchAll(/\bt\(\s*'([a-zA-Z0-9_.]+)'/g)) used.add(m[1]);
    const missing = [...used].filter((k) => !(k in langs.ru));
    expect(missing).toEqual([]);
  });

  test('no non-empty strings are hard-coded in JSX text', () => {
    const root = path.resolve(__dirname, '..');
    const offenders: string[] = [];
    for (const f of [...sources(path.join(root, 'app')), ...sources(path.join(root, 'src/ui'))]) {
      const src = fs.readFileSync(f, 'utf8');
      for (const m of src.matchAll(/<Txt[^>]*>\s*([A-Za-zА-Яа-я][^<{]{2,})</g)) offenders.push(`${path.basename(f)}: ${m[1].trim()}`);
    }
    expect(offenders).toEqual([]);
  });
});
