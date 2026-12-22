"""Checks every Dart package in pubspec.lock against the OSV vulnerability database (https://osv.dev).

Sends only public package names and versions. Exits with 1 when something is found or the answer is incomplete.

    python tools/security/osv_pub.py apps/mobile/pubspec.lock
"""

import json
import re
import sys
import urllib.request

API = "https://api.osv.dev/v1/querybatch"


def hosted_packages(lock: str) -> list[tuple[str, str]]:
    """Name and version of each package from pub.dev. SDK and local packages have no entry in OSV."""
    found = []
    for name, body in re.findall(r"^  (\w+):\n((?:    .*\n)+)", lock, re.M):
        version = re.search(r'^    version: "(.+)"$', body, re.M)
        if version and "\n    source: hosted" in "\n" + body:
            found.append((name, version[1]))
    return found


def main() -> int:
    with open(sys.argv[1], encoding="utf-8") as f:
        packages = hosted_packages(f.read())
    if not packages:
        print("no packages found: has the lock file format changed?")
        return 1
    queries = [{"package": {"ecosystem": "Pub", "name": n}, "version": v} for n, v in packages]
    request = urllib.request.Request(
        API, json.dumps({"queries": queries}).encode(), {"Content-Type": "application/json"}
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        results = json.load(response)["results"]
    if len(results) != len(packages):
        print(f"asked about {len(packages)} packages, got {len(results)} answers")
        return 1
    bad = 0
    for (name, version), result in zip(packages, results, strict=True):
        for vuln in result.get("vulns", []):
            bad += 1
            print(f"{name} {version}: https://osv.dev/vulnerability/{vuln['id']}")
    print(f"{len(packages)} packages checked, {bad} known vulnerabilities")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
