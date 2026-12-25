"""Finds secrets in the repository: fails on anything not already reviewed and listed in known_secrets.json.

The list holds fingerprints (SHA-1) of harmless finds: test phrases, public contract addresses, local passwords. An
entry covers one value in one file, so another value in that file, or the same value elsewhere, is still reported.
Values themselves are never printed.

    pip install detect-secrets==1.5.0
    python tools/security/secret_scan.py                       # check, used in CI
    python tools/security/secret_scan.py --accept "why it is harmless"   # after looking at every line it printed
"""

import json
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
KNOWN = pathlib.Path(__file__).with_name("known_secrets.json")
SKIP = ("package-lock.json", "pubspec.lock", ".png", ".jpg", ".ttf", ".otf", ".ico", ".woff", ".woff2")

# detect-secrets opens files in the system encoding and silently skips what it cannot decode. On Windows that hid
# files with some Chinese characters or curly quotes, and the same check then failed in CI.
UTF8 = {**os.environ, "PYTHONUTF8": "1"}


def list_files() -> list[str]:
    """Tracked files and new ones that are not ignored."""
    listed = subprocess.run(
        ["git", "ls-files", "-z", "-co", "--exclude-standard"], cwd=ROOT, check=True, capture_output=True, encoding="utf-8"
    ).stdout.split("\0")
    known = KNOWN.relative_to(ROOT).as_posix() if KNOWN.is_relative_to(ROOT) else None
    return [f for f in listed if f and not f.endswith(SKIP) and f != known and (ROOT / f).is_file()]


def unreadable(files: list[str]) -> list[str]:
    """Text files that are not UTF-8. The scanner would skip them without a word."""
    bad = []
    for name in files:
        data = (ROOT / name).read_bytes()
        try:
            data.decode("utf-8")
        except UnicodeDecodeError:
            # UTF-16 text is full of zero bytes too, but starts with a mark.
            if b"\0" not in data or data[:2] in (b"\xff\xfe", b"\xfe\xff"):
                bad.append(name)
    return bad


def scan(files: list[str]) -> dict[str, dict[str, str]]:
    """{file: {fingerprint: "type, line"}}"""
    found: dict[str, dict[str, str]] = {}
    for start in range(0, len(files), 100):  # Windows limits the length of a command
        out = subprocess.run(
            [sys.executable, "-m", "detect_secrets", "scan", "--all-files", *files[start : start + 100]],
            cwd=ROOT, check=True, capture_output=True, encoding="utf-8", env=UTF8,
        ).stdout
        for name, hits in json.loads(out)["results"].items():
            found[name.replace("\\", "/")] = {h["hashed_secret"]: f"{h['type']}, line {h['line_number']}" for h in hits}
    return found


def accept(found: dict[str, dict[str, str]], known: dict, reason: str) -> int:
    """Adds the new finds with [reason] and drops entries whose value is gone. Reviewed entries stay as they are."""
    added = 0
    listing = {}
    for name, hits in sorted(found.items()):
        old = known.get(name, [])
        new = sorted(set(hits) - set(old))
        added += len(new)
        if new:
            before = old if isinstance(old, dict) else dict.fromkeys(old, "reviewed before reasons were recorded")
            old = {**before, **dict.fromkeys(new, reason)}
        listing[name] = {h: old[h] for h in sorted(old) if h in hits} if isinstance(old, dict) else [h for h in old if h in hits]
    KNOWN.write_text(json.dumps(listing, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"{added} reviewed finds added")
    return 0


def main(args: list[str]) -> int:
    reason = " ".join(args[1:]).strip()
    if args and (args[0] != "--accept" or not reason):
        print('usage: secret_scan.py [--accept "why it is harmless"]')
        return 2
    files = list_files()
    if not files:
        print("no files to scan")
        return 1
    skipped = unreadable(files)
    for name in skipped:
        print(f"{name}: not UTF-8, cannot be scanned")
    if skipped:
        return 1
    found = scan(files)
    known = json.loads(KNOWN.read_text(encoding="utf-8"))
    if reason:
        return accept(found, known, reason)
    new = [(f, what) for f, hits in found.items() for h, what in hits.items() if h not in known.get(f, [])]
    for name, what in new:
        print(f"{name}: {what}")
    print(f"{len(new)} new possible secrets")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
