"""Run Lighthouse for a URL with desktop/mobile presets and print the key metrics.

Usage: python run_lh.py <label> <url> [runs]
Writes full JSON reports next to this script.
"""
import json
import pathlib
import statistics
import subprocess
import sys

HERE = pathlib.Path(__file__).parent
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"


def run(label: str, url: str, preset: str, idx: int) -> dict:
    out = HERE / f"{label}-{preset}-{idx}.json"
    cmd = [
        "npx", "-y", "lighthouse@12", url,
        "--quiet", "--output=json", f"--output-path={out}",
        "--only-categories=performance,accessibility,best-practices,seo",
        "--chrome-flags=--headless=new --no-first-run --disable-extensions",
    ]
    if preset == "desktop":
        cmd.append("--preset=desktop")
    env = {**__import__("os").environ, "CHROME_PATH": CHROME}
    subprocess.run(cmd, check=True, env=env, shell=True)
    data = json.loads(out.read_text(encoding="utf-8"))
    a = data["audits"]
    cats = data["categories"]
    return {
        "perf": round(cats["performance"]["score"] * 100),
        "a11y": round(cats["accessibility"]["score"] * 100),
        "bp": round(cats["best-practices"]["score"] * 100),
        "seo": round(cats["seo"]["score"] * 100),
        "FCP_ms": round(a["first-contentful-paint"]["numericValue"]),
        "LCP_ms": round(a["largest-contentful-paint"]["numericValue"]),
        "TBT_ms": round(a["total-blocking-time"]["numericValue"]),
        "CLS": round(a["cumulative-layout-shift"]["numericValue"], 3),
        "SI_ms": round(a["speed-index"]["numericValue"]),
        "bytes_kb": round(a["total-byte-weight"]["numericValue"] / 1024),
    }


def main() -> None:
    label, url = sys.argv[1], sys.argv[2]
    runs = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for preset in ("desktop", "mobile"):
        results = [run(label, url, preset, i) for i in range(runs)]
        med = {k: statistics.median(r[k] for r in results) for k in results[0]}
        print(json.dumps({"label": label, "url": url, "preset": preset, "runs": runs, "median": med}))


if __name__ == "__main__":
    main()
