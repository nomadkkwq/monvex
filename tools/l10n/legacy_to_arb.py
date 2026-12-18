#!/usr/bin/env python3
"""Convert the legacy i18next translations into Flutter ARB files.

    python tools/l10n/legacy_to_arb.py

Input:  src/i18n/{en,ru,zh,ar}.json   (legacy Expo app, nested keys, {{name}} placeholders)
        tools/l10n/mobile_strings.json (strings added for the Flutter app, per language)
Output: apps/mobile/lib/l10n/app_{lang}.arb

Keys are flattened to camelCase: "send.errors.addressFormat" -> "sendErrorsAddressFormat",
"security.level_high" -> "securityLevelHigh". English is the template; a key missing in another
language falls back to English at runtime (Flutter gen-l10n behaviour) and is listed in
apps/mobile/build/untranslated.json after `flutter gen-l10n`.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "src" / "i18n"
EXTRA = ROOT / "tools" / "l10n" / "mobile_strings.json"
OUT = ROOT / "apps" / "mobile" / "lib" / "l10n"
LANGS = ["en", "ru", "zh", "ar"]
PLACEHOLDER = re.compile(r"\{(\w+)\}")


def camel(path: str) -> str:
    parts = [p for p in re.split(r"[._]", path) if p]
    key = parts[0] + "".join(p[:1].upper() + p[1:] for p in parts[1:])
    if not re.fullmatch(r"[a-z][A-Za-z0-9]*", key):
        raise SystemExit(f"cannot make a Dart identifier from {path!r} -> {key!r}")
    return key


def flatten(obj: dict, prefix: str = "") -> dict[str, str]:
    out: dict[str, str] = {}
    for k, v in obj.items():
        path = f"{prefix}{k}"
        if isinstance(v, dict):
            out.update(flatten(v, path + "."))
        else:
            key = camel(path)
            if key in out:
                raise SystemExit(f"key collision: {path!r} -> {key!r}")
            out[key] = str(v)
    return out


def convert(text: str) -> str:
    text = re.sub(r"\{\{\s*(\w+)\s*\}\}", r"{\1}", text)
    return text.replace("EXPO_PUBLIC_API_URL", "MONVEX_API_URL")


def main() -> int:
    extra = json.loads(EXTRA.read_text(encoding="utf-8"))
    tables: dict[str, dict[str, str]] = {}
    for lang in LANGS:
        legacy = flatten(json.loads((SRC / f"{lang}.json").read_text(encoding="utf-8")))
        table = {k: convert(v) for k, v in legacy.items()}
        table.update(extra.get(lang, {}))
        tables[lang] = table

    template = tables["en"]
    missing_extra = set().union(*(extra.get(lang, {}).keys() for lang in LANGS)) - template.keys()
    if missing_extra:
        raise SystemExit(f"keys without an English text: {sorted(missing_extra)}")

    OUT.mkdir(parents=True, exist_ok=True)
    for lang, table in tables.items():
        arb: dict[str, object] = {"@@locale": lang}
        for key in sorted(table):
            if key not in template:
                print(f"warning: {lang}.{key} has no English template, skipped", file=sys.stderr)
                continue
            text = table[key]
            names = PLACEHOLDER.findall(text)
            allowed = set(PLACEHOLDER.findall(template[key]))
            if not set(names) <= allowed:
                print(f"warning: {lang}.{key} uses placeholders {set(names) - allowed}, kept English", file=sys.stderr)
                continue
            if text.count("{") != len(names) or text.count("}") != len(names):
                raise SystemExit(f"{lang}.{key}: unbalanced braces in {text!r}")
            arb[key] = text
            if lang == "en" and names:
                arb[f"@{key}"] = {"placeholders": {n: {"type": "Object"} for n in dict.fromkeys(names)}}
        (OUT / f"app_{lang}.arb").write_text(json.dumps(arb, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"app_{lang}.arb: {sum(1 for k in arb if not k.startswith('@'))} messages")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
