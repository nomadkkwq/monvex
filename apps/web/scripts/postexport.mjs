// Post-export fix-up for static hosting.
//
// `next build` (output: "export") writes per-segment RSC prefetch payloads as nested folders, e.g.
//   out/app/login/__next.app/!KGF1dGgp/login/__PAGE__.txt
// while the client router requests the flattened name
//   /app/login/__next.app.!KGF1dGgp.login.__PAGE__.txt
// Plain static servers then answer 404 (harmless — navigation falls back to the full payload — but noisy and
// wasteful). This script writes the flattened copy next to each nested file. It never modifies or deletes files.
import { copyFileSync, existsSync, readdirSync, statSync } from "node:fs";
import path from "node:path";

const OUT = path.resolve(import.meta.dirname, "..", "out");
let written = 0;

function walkSegments(baseDir, dirName, rel = []) {
  const full = path.join(baseDir, dirName, ...rel);
  for (const entry of readdirSync(full)) {
    const entryPath = path.join(full, entry);
    if (statSync(entryPath).isDirectory()) {
      walkSegments(baseDir, dirName, [...rel, entry]);
    } else if (entry.endsWith(".txt")) {
      const flat = path.join(baseDir, [dirName, ...rel, entry].join("."));
      if (!existsSync(flat)) {
        copyFileSync(entryPath, flat);
        written += 1;
      }
    }
  }
}

function walk(dir) {
  for (const entry of readdirSync(dir)) {
    if (entry === "_next") continue;
    const entryPath = path.join(dir, entry);
    if (!statSync(entryPath).isDirectory()) continue;
    if (entry.startsWith("__next.")) walkSegments(dir, entry);
    else walk(entryPath);
  }
}

if (!existsSync(OUT)) {
  console.error("out/ not found: run next build first");
  process.exit(1);
}
walk(OUT);
console.warn(`postexport: wrote ${written} flattened segment payload(s)`);
