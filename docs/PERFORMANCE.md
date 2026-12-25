# Web performance: before and after

All numbers below come from real Lighthouse runs on this machine on 2026-12-18. None are estimated. Where a target was missed, it says so.

## Method

- **Lighthouse:** 12.8.2 (`npx lighthouse@12`) with headless Chrome 159 on Windows 11.
- **Settings:** default simulated throttling.
  - Mobile: 150 ms RTT, about 1.6 Mbps, 4× CPU slowdown.
  - Desktop: the `--preset=desktop` settings.
- **Runs:** each value is the **median of 3 runs**, except where marked.
- **Helper script:** [`tools/lighthouse/run_lh.py`](../tools/lighthouse/run_lh.py).
- **Two serving conditions**, because the baseline used a server without compression:
  - **Raw:** `python -m http.server`, with no compression. This is the same method as the baseline.
  - **Gzip:** `npx serve@14`, with gzip, which is how any real static host or CDN serves files.
- **Builds:** the legacy app was built with `npx expo export --platform web` from the unmodified repository. The new app was built with `npm run build` in `apps/web`.
- **INP:** Lighthouse navigation runs cannot measure INP, because INP needs real user input. Total Blocking Time (TBT) is the lab proxy reported here. Real INP needs field data, such as CrUX or a RUM script, after deployment.

## Results

### Legacy Expo web app (before)

| Page | Serving | Preset | Perf | LCP | FCP | TBT | CLS | Transfer |
|---|---|---|---|---|---|---|---|---|
| `/?single=1` (wallet) | raw | desktop | 66 | 5.14 s | 1.68 s | 28 ms | 0.006 | 5,459 KB |
| `/?single=1` (wallet) | raw | mobile | **44** | **30.9 s** | 10.1 s | 488 ms | 0.010 | 5,459 KB |
| `/` (two-phone demo, 1 run) | raw | desktop | 57 | 5.73 s | 3.23 s | 120 ms | 0.008 | 6,491 KB |
| `/` (two-phone demo, 1 run) | raw | mobile | 30 | 26.3 s | 11.9 s | 1,438 ms | 0.026 | 6,485 KB |
| `/?single=1` (wallet) | gzip | desktop | 88 | 2.09 s | 0.97 s | 49 ms | 0.006 | 1,804 KB |
| `/?single=1` (wallet) | gzip | mobile | **54** | **10.6 s** | 4.22 s | 406 ms | 0.010 | 1,804 KB |

The legacy bundle is a single 2.65 MB `__common` chunk (707 KB gzipped) plus a 1.15 MB entry chunk, loaded on every page.

### New Next.js app (`apps/web`, after)

| Page | Serving | Preset | Perf | A11y | BP | SEO | LCP | FCP | TBT | CLS | Transfer |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `/` landing | gzip | desktop | **100** | 100 | 100 | 100 | 0.53 s | 0.19 s | 0 ms | 0 | 199 KB |
| `/` landing | gzip | mobile | **98** | 100 | 100 | 100 | **2.24 s** | 0.61 s | 98 ms | 0 | 199 KB |
| `/security/` | gzip | desktop | 100 | 100 | 100 | 100 | 0.53 s | 0.18 s | 0 ms | 0 | 197 KB |
| `/security/` | gzip | mobile | 97 | 100 | 100 | 100 | 2.28 s | 0.61 s | 117 ms | 0 | 197 KB |
| `/app/login/` | gzip | desktop | 100 | 100 | 100 | 66* | 0.53 s | 0.19 s | 0 ms | 0 | 214 KB |
| `/app/login/` | gzip | mobile | 97 | 100 | 100 | 66* | 2.41 s | 0.69 s | 123 ms | 0 | 214 KB |
| `/pay/?id=…` (live request from the API) | gzip | desktop | 100 | 100 | 100 | 66* | 0.58 s | 0.17 s | 0 ms | 0.005 | 212 KB |
| `/pay/?id=…` (live request from the API) | gzip | mobile | 96 | 100 | 100 | 66* | **2.57 s** | 0.61 s | 139 ms | 0.013 | 212 KB |
| `/` landing | raw | desktop | 99 | 100 | 100 | 100 | 0.85 s | 0.27 s | 0 ms | 0 | 566 KB |
| `/` landing | raw | mobile | 84 | 100 | 100 | 100 | **4.35 s** | 0.91 s | 141 ms | 0 | 566 KB |

\* `/app/*` and `/pay/` deliberately send `noindex`. Lighthouse's SEO score counts that as a failure, but it is the intended behaviour for private dashboard pages and one-off payment links.

\*\* The `/pay/` run measured the page against the real FastAPI backend and PostgreSQL. The payment request it loaded was created for the measurement and deleted afterwards.

### Targets

| Target | Result |
|---|---|
| Desktop Performance ≥ 90 | **Met:** 99–100 on every page measured, raw and gzip |
| Mobile Performance ≥ 80 | **Met:** 96–98 with gzip; 84 raw |
| CLS < 0.1 | **Met:** 0 to 0.013 everywhere |
| LCP < 2.5 s (mobile, lab) | **Met** with gzip for `/` (2.24 s), `/security/` (2.28 s) and `/app/login/` (2.41 s). **Missed by 70 ms** on `/pay/` (2.57 s): its main content waits for the API response. **Missed** under raw serving (4.35 s). Static hosting must have compression enabled |
| INP < 200 ms | **Not measurable in the lab.** TBT, the lab proxy, is 98–139 ms on mobile |

## What changed and why it helped

1. **Static pre-rendered HTML instead of a client-rendered single-page app.**
   - Every route is generated at build time (`output: "export"`), so text appears before any JS runs.
   - Mobile FCP went from 10.1 s to 0.9 s, both measured uncompressed.
2. **Route-level code splitting.**
   - Marketing pages load only the framework runtime: 175 KB gzipped, against 707 KB plus the entry chunk before.
   - React Query and the API client load only on `/app/*`.
   - The QR encoder is imported on demand (`import("qrcode")`) only where a QR code is shown.
3. **CSS inlined into the HTML** (`experimental.inlineCss`).
   - This removed three render-blocking stylesheet requests.
   - Raw mobile FCP went from 1.81 s to 0.90 s.
4. **Fonts.**
   - Inter is self-hosted through `next/font`: a Latin subset in WOFF2, preloaded, with `display: swap` and a metric-matched fallback (`adjustFontFallback`), so CLS stays at 0.
   - Greek and currency glyphs were removed from the hero, because they pulled in about 100 KB of extra font subsets.
5. **No prefetching from marketing pages.**
   - Viewport prefetching of `/app/*` payloads added about 25 KB and extra CPU work before LCP: mobile LCP was 2.57 s with prefetching and 2.24 s without.
   - Dashboard navigation still prefetches.
6. **No layout shift by construction.**
   - The hero illustration is pure CSS with a fixed `aspect-ratio`.
   - Skeletons reserve the final height.
   - The payment card has a fixed minimum height.
7. **`prefers-reduced-motion`.** All animations and transitions are disabled when the user asks for reduced motion.
8. **Export fix-up** (`scripts/postexport.mjs`).
   - Next 16's static export writes per-segment prefetch payloads as nested folders, but its router requests flattened file names.
   - The script writes the flattened copies. Without them, every client navigation logged 404s, which also cost the Best Practices score (96 → 100).
9. **Accessibility.**
   - The subtle text colour was raised from `#5D626A` to `#80858D`, for at least 4.5:1 contrast on every surface. The pay page footnote had failed the contrast check.
   - Pages have a skip link, landmarks, labelled form fields, `aria-live` status messages and visible focus rings.

## Remaining work

- **Deploy behind a CDN with Brotli or gzip.** Without compression, mobile LCP is 4.35 s.
- **Measure real INP and LCP with field data after launch.**
- **`/pay/` mobile LCP is 2.57 s.** Rendering the request on the server would remove the API round trip from the critical path, but that needs an SSR host instead of static export. A cheaper option is to cache the public request JSON at the CDN.
- **The legacy two-phone demo** (`npm run demo` at the repository root) has not been optimised; it is scheduled for retirement.
