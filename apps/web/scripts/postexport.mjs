// Post-export steps for static hosting: flattened prefetch files, security policy, host headers.
//
// 1. Prefetch files.
// `next build` (output: "export") writes per-segment RSC prefetch payloads as nested folders, e.g.
//   out/app/login/__next.app/!KGF1dGgp/login/__PAGE__.txt
// while the client router requests the flattened name
//   /app/login/__next.app.!KGF1dGgp.login.__PAGE__.txt
// Plain static servers then answer 404 (harmless — navigation falls back to the full payload — but noisy and
// wasteful). This script writes the flattened copy next to each nested file.
//
// 2. Content-Security-Policy. A static host cannot send a nonce, but every page is final now, so each inline script is
// allowed by its SHA-256 hash and nothing else can run: an injected <script> or onclick= is blocked by the browser.
// Styles keep 'unsafe-inline' because React writes style attributes.
//
// 3. out/_headers (Netlify, Cloudflare Pages) with the headers a page cannot set for itself. deploy/nginx.conf has the
// same for nginx.
import { createHash } from "node:crypto";
import { copyFileSync, existsSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import path from "node:path";

import nextEnv from "@next/env";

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

// ------------------------------------------------------------------------------------------ security policy

// Same .env files as `next build`, so the policy allows exactly the API address compiled into the bundle.
nextEnv.loadEnvConfig(path.resolve(import.meta.dirname, ".."));
const apiOrigin = new URL(process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8000/v1").origin;

/** Inline scripts the browser would execute. JSON-LD and other data blocks are not scripts to CSP. */
function inlineScripts(html) {
  return [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)]
    .filter(([, attrs]) => !/\bsrc=/.test(attrs) && !/type="application\/(ld\+)?json"/.test(attrs))
    .map(([, , code]) => code);
}

function addPolicy(file) {
  const html = readFileSync(file, "utf8");
  if (/\son[a-z]+="/i.test(html.replace(/<script\b[\s\S]*?<\/script>/g, ""))) {
    throw new Error(`${file}: inline event handlers cannot be allowed by hash`);
  }
  const hashes = new Set(
    inlineScripts(html).map((code) => `'sha256-${createHash("sha256").update(code, "utf8").digest("base64")}'`),
  );
  const policy = [
    "default-src 'self'",
    `script-src 'self' ${[...hashes].join(" ")}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data:",
    "font-src 'self'",
    `connect-src 'self' ${apiOrigin}`,
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'self'",
  ].join("; ");
  // First in <head>: a policy does not apply to what the browser has already parsed.
  const head = html.match(/<head[^>]*>/);
  if (!head) throw new Error(`${file}: no <head>`);
  const at = head.index + head[0].length;
  writeFileSync(file, `${html.slice(0, at)}<meta http-equiv="Content-Security-Policy" content="${policy}"/>${html.slice(at)}`);
}

let pages = 0;
for (const entry of readdirSync(OUT, { recursive: true })) {
  if (!entry.endsWith(".html")) continue;
  addPolicy(path.join(OUT, entry));
  pages += 1;
}
console.warn(`postexport: security policy on ${pages} page(s), API ${apiOrigin}`);

writeFileSync(
  path.join(OUT, "_headers"),
  `/*
  Content-Security-Policy: frame-ancestors 'none'
  Strict-Transport-Security: max-age=63072000; includeSubDomains
  X-Content-Type-Options: nosniff
  X-Frame-Options: DENY
  Referrer-Policy: strict-origin-when-cross-origin
  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=()
  Cross-Origin-Opener-Policy: same-origin

/_next/static/*
  Cache-Control: public, max-age=31536000, immutable
`,
);
