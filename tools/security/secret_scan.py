"""Finds secrets in the repository: fails on anything not already reviewed and listed in known_secrets.json.

The list holds fingerprints (SHA-1) of harmless finds: test phrases, public contract addresses, local passwords.

    pip install detect-secrets==1.5.0
    python tools/security/secret_scan.py            # check, used in CI
    python tools/security/secret_scan.py --accept   # after looking at every line it printed
"""

import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
KNOWN = pathlib.Path(__file__).with_name("known_secrets.json")
SKIP = ("package-lock.json", "pubspec.lock", ".png", ".jpg", ".ttf", ".otf", ".ico", ".woff", ".woff2")


def scan() -> dict[str, dict[str, str]]:
    """{file: {fingerprint: "type, line"}} for tracked files and new ones that are not ignored."""
    listed = subprocess.run(
        ["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, check=True, capture_output=True, encoding="utf-8"
    ).stdout.splitlines()
    files = [f for f in listed if not f.endswith(SKIP) and f != KNOWN.relative_to(ROOT).as_posix()]
    if not files:
        raise SystemExit("no files to scan")
    found: dict[str, dict[str, str]] = {}
    for start in range(0, len(files), 100):  # Windows limits the length of a command
        out = subprocess.run(
            [sys.executable, "-m", "detect_secrets", "scan", "--all-files", *files[start : start + 100]],
            cwd=ROOT, check=True, capture_output=True, encoding="utf-8",
        ).stdout
        for name, hits in json.loads(out)["results"].items():
            found[name.replace("\\", "/")] = {h["hashed_secret"]: f"{h['type']}, line {h['line_number']}" for h in hits}
    return found


def main() -> int:
    found = scan()
    if "--accept" in sys.argv:
        listing = {name: sorted(hits) for name, hits in sorted(found.items())}
        KNOWN.write_text(json.dumps(listing, indent=1) + "\n", encoding="utf-8", newline="\n")
        print(f"{sum(map(len, listing.values()))} reviewed finds saved")
        return 0
    known = json.loads(KNOWN.read_text(encoding="utf-8"))
    new = [(f, what) for f, hits in found.items() for h, what in hits.items() if h not in known.get(f, [])]
    for name, what in new:
        print(f"{name}: {what}")
    print(f"{len(new)} new possible secrets")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main())
