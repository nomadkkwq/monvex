# MONVEX migration status

Branch: `migration/monvex-platform`. The migration is in commit `3f985b5`; the design, performance and security upgrade in `9cfbc9b`, the secret scan fix in `ce8af5c`; all three are pushed. **The changes of the technical audit of 2026-12-25 are not committed yet** ([`MONVEX_TECHNICAL_AUDIT.md`](../MONVEX_TECHNICAL_AUDIT.md)). The legacy Expo app (`app/`, `src/`)
is untouched and still the only build that has run on phones. User changes kept as they were:
`index.ts`, `public/demo.html`, `src/ui/webScrollbar.ts`. Old drafts moved with `git mv` to
`docs/legacy/`.

Last updated: 2026-12-25.

## Checks run on the final tree

Run on 2026-12-25 unless a date says otherwise.

| Part | Command | Result |
| --- | --- | --- |
| Backend | `pytest -q` (SQLite) | 146 passed, 5 skipped (need row locks) |
| Backend | `pytest -q` (PostgreSQL 18) | 151 passed |
| Backend | `ruff check .`, `ruff format --check .`, `mypy app` | clean |
| Backend | Alembic up, down, up and `alembic check` on PostgreSQL | OK (2026-12-22) |
| Web | `npm run check` (tsc, ESLint, vitest, build) | clean; 65 tests passed |
| Web | every page opened in Chrome against the local API and live testnet data | no script policy violations |
| Mobile | `dart format`, `flutter analyze` | clean |
| Mobile | `flutter test` | 125 passed |
| Dependencies | `pip-audit`, `npm audit`, `tools/security/osv_pub.py` | no known vulnerabilities in the backend, web and mobile. The legacy Expo app has 9 (4 high, 5 moderate) |
| Legacy Expo app | `npm run typecheck`, `npx jest` | clean; 117 passed |
| Secrets | `tools/security/secret_scan.py` | nothing new |
| Mobile | `flutter build apk` / iOS build | **not run**: no Android SDK; iOS needs macOS |
| CI | `.github/workflows/ci.yml` | green on GitHub for `ce8af5c`; not yet run for the uncommitted changes |
| Infra | `infra/docker-compose.yml` | **not run** (Docker not installed here) |

## Implemented

| Area | What exists |
| --- | --- |
| Backend `apps/backend` | FastAPI `/v1`, 61 operations: auth (argon2id, rotating refresh tokens), watch-only wallets with address-ownership challenges, transaction reports with server-side on-chain verification, payment requests (public page + merchant API keys), notifications, market data, exchange quotes (DEMO), admin, idempotency, rate limits, one error envelope, OpenAPI in `docs/api/openapi.json` |
| Web `apps/web` | Next.js 16 static export: landing, security, demo, public `/pay`, `/app/*` dashboard on the same API |
| Mobile `apps/mobile` | Flutter app with every required screen: splash, onboarding, account sign-in/registration, wallet creation, phrase, verification, import, PIN, biometrics, unlock, dashboard, portfolio, asset details, send (confirm, PIN, result), receive (QR, payment link), QR scanner, history, transaction details, swap, buy, sell, currency, language, security, change PIN, show phrase, mode, notifications, delete wallet |
| Mobile wallet core | BIP-39/32 with the legacy derivation paths, address checks, EIP-1559 signing, TRON transaction verification and signing, PIN vault (scrypt + AES-256-GCM in secure storage), Sepolia/Nile/Testnet4 clients, demo ledger, payment links, API client |
| Docs | `PROJECT_AUDIT.md`, `NEW_ARCHITECTURE.md`, `FEATURE_MAPPING.md`, `PERFORMANCE.md`, `SECURITY.md`, `api/README.md`, app READMEs, env examples (`apps/backend/.env.example`, `apps/web/.env.example`, `apps/mobile/config/dart_defines.example.json`) |

## Design, performance and security upgrade (2026-12-22 and 23)

| Area | What changed |
| --- | --- |
| Design | One set of colours, radii, spacing and timing for the app (`apps/mobile/lib/ui/theme.dart`, `motion.dart`) and the web (`apps/web/src/app/globals.css`). Price charts, transaction progress, offline and connecting states, last known balances marked as such |
| Motion | 120, 220 and 340 ms, one curve, off when the system asks for reduced motion. Amounts never count up or down |
| Security | All findings of [`SECURITY_AUDIT.md`](SECURITY_AUDIT.md) except W3, which is accepted for now |
| Performance | Measured in [`PERFORMANCE_AUDIT.md`](PERFORMANCE_AUDIT.md) |
| Database | Migration `0002`: remembered refresh tokens, one transaction per payment request, two indexes. If two existing requests share a transaction the migration stops, and someone has to look at them |
| CI | New job `scan`: package vulnerabilities and secrets |

## By environment

| Mode | State |
| --- | --- |
| DEMO | Local demo ledger on the phone; buy, sell, swap and transfers are simulated and labelled (banner on every screen, "Demo" notes, simulated hashes). Demo prices are marked synthetic |
| TESTNET (default) | Real transactions: ETH on Sepolia and TRX / USDT on Nile are signed on the phone and broadcast to public endpoints; BTC Testnet4 receive only. Status from the chain; with an account, the server verifies and tracks confirmations. Tested with fake RPCs and verifier tests, **not yet broadcast from a device in this migration** (the backend's chain reads were smoke-tested against live testnets on 2026-12-18) |
| PRODUCTION | Disabled in the app (`productionReady = false`, not selectable) and refused by the API unless four operator flags are set |

## Not implemented

| Item | Notes |
| --- | --- |
| Buy, sell, swap, bank payments, Apple Pay / Google Pay with real providers | `NOT_CONFIGURED`; need licensed partners |
| BTC sending | Needs UTXO selection and PSBT signing |
| Address book (contacts) | Legacy only |
| Analytics cash-flow view | Legacy only |
| Light / system theme | The Flutter app is dark only |
| Push notifications | Token endpoint exists; no delivery provider; the app does not register |
| OS deep links (payment links opening the app from the camera) | Links work through the in-app scanner; App Links / Universal Links need a real domain |
| Certificate pinning, root/jailbreak detection | See `SECURITY.md` |
| Web: a host that uses the ready headers, `httpOnly`-cookie sessions | See `SECURITY.md` |
| Chinese and Arabic for the new mobile strings | Fall back to English |
| Importing legacy app data | Not planned: users restore with the phrase. Legacy settings, demo balances and contacts do not carry over |

## Exact next steps

1. Install the Android SDK (Android Studio), run `flutter build apk --debug` in `apps/mobile`, then on a
   phone: create and import a wallet, send Sepolia ETH and Nile TRX/USDT from faucets, scan a QR, check
   FLAG_SECURE on the phrase screens, auto-lock, and biometrics (after adding a new finger the app must ask for the
   PIN). Cut the connection during a send: the app must say the result is unknown. Repeat on iOS with Xcode.
2. Run the backend locally (`infra/docker-compose.yml` or a local PostgreSQL), build the app with
   `--dart-define-from-file=config/dart_defines.json`, sign in, send a testnet transfer and confirm the
   server moves it from `pending` to `confirmed`.
3. Commit and push the audit changes (after review) and check the CI run.
4. Port contacts and the analytics view; add light theme if still wanted.
5. Work through [`PRODUCTION_READINESS.md`](PRODUCTION_READINESS.md).
6. Retire the Expo app only after steps 1–2 pass on real devices.

## Decisions recorded

- Derivation paths unchanged: ETH `m/44'/60'/0'/0/0`, TRON `m/44'/195'/0'/0/0`, BTC `m/84'/1'/0'/0/0`; covered by tests.
- New phrases have 24 words, as in legacy; 12-word import is supported. Default mode TESTNET; DEMO opt-in.
- Stricter than legacy: EIP-681 with a non-Sepolia chain id or a token call is rejected; BTC uses Testnet4 only; no TronGrid or Etherscan keys ship in the app; the Ethereum chain id and every recipient are checked right before signing.
- The legacy plain-text phrase key (`vault.mnemonic.v1`) is not read by the Flutter app.
- Material widgets come from `package:material_ui` (Flutter 3.47+); the app uses the platform font (Inter is not bundled).

## Production blockers

See [`PRODUCTION_READINESS.md`](PRODUCTION_READINESS.md). In short: mainnet configuration and reliable RPC
providers; licensed partners for fiat and exchange; biometrics checked on real phones; an external security audit; the official bundle id
(`com.monvex.monvex` is a placeholder); legal review and licences; device testing and store builds.
