# MONVEX web (Next.js)

The public website and the companion dashboard. It talks to the same FastAPI backend as the mobile app.

- **Public pages:** `/` (landing), `/security/` and `/demo/`. Each has SEO metadata, Open Graph tags, JSON-LD, `sitemap.xml` and `robots.txt`.
- **Payment page:** `/pay/?id=…` is the public page for a payment request. It shows a QR code and the network warning, and it polls until the payment is verified on chain.
- **Dashboard (`/app/*`):**
  - sign in and register;
  - a watch-only overview of the public addresses registered to the account;
  - transactions, with on-demand re-verification;
  - payment requests;
  - the merchant profile and API keys;
  - notifications and settings;
  - a Testnet / Demo mode switch. Demo screens are always labelled.

**The website never generates, imports or stores recovery phrases or private keys.** The older Expo web build kept the phrase in `localStorage`; that design was not carried over. Signing happens only in the mobile app.

## Run

```powershell
cd apps/web
npm install
copy .env.example .env.local     # NEXT_PUBLIC_API_URL, NEXT_PUBLIC_SITE_URL (public values only)
npm run dev                      # http://localhost:3000; API expected at http://localhost:8000/v1
npm run build                    # static export to out/ (then scripts/postexport.mjs)
npm start                        # serves out/ with compression on :3000
```

The API must allow the web origin in `MONVEX_CORS_ORIGINS`.

## Checks

These were run on 2026-12-25:

| Command | Result |
|---|---|
| `npm run typecheck` | `tsc --noEmit`: clean |
| `npm run lint` | ESLint (`eslint-config-next` core-web-vitals + TypeScript): clean |
| `npm test` | Vitest, 65 tests: formatting, chart data, amount validation, API client (error envelope, single-flight token refresh, idempotency headers, public endpoints sending no token), components, and an API contract test against `docs/api/openapi.json` |
| `npm run build` | 18 static routes, then the security policy is written into every page |

Lighthouse results and the measurement method are in [`docs/PERFORMANCE.md`](../../docs/PERFORMANCE.md).

## Notes

- **Session tokens.**
  - The access token is kept in memory only.
  - The rotating refresh token is kept in `sessionStorage`, so it is scoped to the tab and cleared when the tab closes.
  - Script on this origin could read it. That is why the site loads no third-party scripts and ships a Content-Security-Policy. See `docs/SECURITY.md` for the planned cookie-based backend-for-frontend.
- **Static hosting must:**
  - compress responses (Brotli or gzip);
  - send the headers from `out/_headers` (Netlify and Cloudflare Pages read the file themselves) or `deploy/nginx.conf`. The script policy is already in every page;
  - publish `out/` unchanged: a host that rewrites inline scripts breaks their hashes.
- **ESLint is pinned to 9.x.** `eslint-config-next@16.5.3` depends on `eslint-plugin-react`, which declares support only up to ESLint 9. Upgrade when the plugin supports ESLint 10.
