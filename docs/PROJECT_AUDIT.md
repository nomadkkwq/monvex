# MONVEX — Project Audit (pre-migration)

Audit date: 2026-12-18. Audited revision: `e983269` on `main` plus the uncommitted working-tree changes present at
that time (`index.ts`, `public/demo.html`, `src/ui/webScrollbar.ts`). The previous Russian-language audit and
security notes from the Expo stage are preserved in `docs/legacy/`.

Legend: ✅ works · 🧪 works on test networks only · 🎭 simulated (demo) · ⛔ missing.

## 1. Applications and packages

The repository contained **one application**: an Expo SDK 58 / React Native 0.88 / TypeScript app using Expo Router.
The same code base served three surfaces:

| Surface | How it is produced | Purpose |
|---|---|---|
| iOS / Android app | Expo (Expo Go or dev build) | The non-custodial wallet |
| Web build of the app | `react-native-web` through `expo export --platform web` | Testing the wallet on a laptop; `/?single=1` |
| Two-phone demo page | `public/demo.html`, two `<iframe>`s of the web build (`/?device=a`, `/?device=b`) | Sales/demo presentation |

There was **no backend**, **no marketing website**, **no merchant dashboard** and **no admin dashboard**. The backend
existed only as a design (`docs/legacy/BACKEND_ARCHITECTURE_draft_ru.md`, NestJS) and an API draft.

## 2. Directory map

| Path | Content |
|---|---|
| `app/` | 34 Expo Router screens (see §3) |
| `src/core/` | Mnemonic (BIP39), derivation (BIP32/44/84), address validation, amounts, payment links, chain clients (`eth`, `tron`, `tronTx`, `btc`) |
| `src/security/` | Vault (SecureStore), PIN (scrypt), biometrics gate, auto-lock, redacting logger, onboarding draft |
| `src/services/` | Prices (CoinGecko), FX formatting, balances, history, portfolio chart, incoming-tx watcher, demo on/off-ramp, swap quote |
| `src/store/` | Zustand stores: settings, wallet (no secrets), session, send draft, contacts, notifications, security log |
| `src/env/` | DEMO / TESTNET / PRODUCTION modes, production blockers, legacy (Qalqan → MONVEX) storage migration |
| `src/integrations/` | Provider interfaces (on/off-ramp, wallet pay, swap, FX, merchant QR, bank, push) + `NOT_CONFIGURED` proxy |
| `src/demo/` | Per-iframe device storage, simulated ledger shared through `localStorage` |
| `src/i18n/` | `en`, `ru`, `zh`, `ar` (RTL); 450 keys each |
| `src/ui/` | Theme (graphite + `#FF5B37` accent, Inter), 25 components, motion helpers, PIN sheet, toast |
| `public/` | `demo.html`, Inter font files |
| `assets/` | App icons, splash, Inter TTF (OFL) |
| `__tests__/` | 17 Jest suites |

## 3. Screen inventory (Expo Router)

| Route | Screen |
|---|---|
| `index` | Boot redirect |
| `welcome` | Onboarding / landing (create or import) |
| `create/warning` | Three safety acknowledgements before showing the phrase |
| `create/seed` | 24-word phrase display (screenshots blocked) |
| `create/verify` | Verification quiz (4 questions; phrase regenerated on first mistake) |
| `import` | Import 12/24 words with word suggestions and checksum validation |
| `pin/set`, `pin/confirm` | 6-digit PIN with weak-PIN rejection |
| `biometrics` | Optional biometric unlock opt-in |
| `unlock` | PIN / biometric unlock, lockout countdown, "forgot PIN" reset |
| `(tabs)/index` | Dashboard: total or per-asset balance, 24 h change, chart (1D/1W/1M/1Y), actions, assets, recent tx, notifications bell, scanner |
| `(tabs)/history` | Transaction history with type and asset filters |
| `(tabs)/analytics` | Inflow / outflow / fees / counts, cash-flow bars, allocation donut |
| `(tabs)/settings` | Settings hub |
| `asset/[id]` | Asset details: balance, price chart, address, tx list |
| `receive/index`, `receive/[id]` | Asset/network picker, QR + address, amount request link |
| `send/index`, `send/[id]`, `send/confirm`, `send/result` | Asset picker, form (address, amount, max, contacts, lookalike warning), confirmation with fee, result with status polling |
| `scan` | Camera QR scanner + paste field |
| `swap` | Swap (DEMO simulated; NOT_CONFIGURED otherwise) |
| `buy`, `sell` | Buy / sell (DEMO simulated; NOT_CONFIGURED otherwise) |
| `notifications` | In-app notification centre |
| `contacts/index`, `contacts/edit` | Address book |
| `security` | Security level checklist, biometrics, auto-lock, PIN change, hide balances, device + security log |
| `settings/mode` | DEMO / TESTNET / PRODUCTION (blocked, lists missing conditions) |
| `settings/pin` | Change PIN |
| `settings/seed` | Reveal recovery phrase (PIN-gated, screenshots blocked) |

Language, currency and theme selection live inside the settings hub as sheets.

## 4. Navigation structure

Stack navigator (`app/_layout.tsx`) with a route guard: no wallet → `welcome`; wallet but locked → `unlock`;
unlocked on onboarding routes → `(tabs)`. Tabs: Home, History, Analytics, Settings. `scan` is a modal.
The whole shell is re-mounted (`key={mode}`) when the app mode changes, and the React Query cache is cleared so demo
and testnet data never mix.

## 5. Reusable UI components

`AssetIcon`, `AssetRow`, `Banner`, `BarChart`, `Button`, `Card`, `Checkbox`, `Donut`, `Field`, `Glass`, `IconButton`,
`LineChart`, `ListRow`, `Logo`, `PinPad`, `Screen`, `Section`, `SeedGrid`, `Segmented`, `Sheet`, `Skeleton`,
`TestnetBanner`, `Toast`, `Toggle`, `Txt`, plus `AssetPicker`, `PinVerify`, `ResetWalletSheet`, `TxList`, `Demo`,
`NotConfigured`. Motion helpers: `Appear`, `CountText`, spring presets; all respect "reduce motion".

## 6. Blockchain integrations

| Chain | Network | Read | Write | Notes |
|---|---|---|---|---|
| Ethereum | Sepolia (11155111) | ✅🧪 balance, receipts, history (Etherscan V2 / Blockscout) | ✅🧪 EIP-1559 signed locally with `ethers` | Multiple public RPC fallbacks |
| TRON | Nile | ✅🧪 TRX + TRC-20 USDT balances, history (TronGrid) | ✅🧪 TRX, USDT TRC-20 | Unsigned tx from TronGrid is **decoded and verified** (owner, recipient, amount, contract, `transfer` data, fee limit, expiry, `sha256(raw)==txID`) before local signing |
| Bitcoin | Testnet4 | ✅🧪 balance + history (mempool.space) | ⛔ sending disabled ("Soon") | BIP84 P2WPKH |
| USDT ERC-20 | Sepolia | 🎭 demo ledger only | 🎭 | No official USDT on Sepolia |

Derivation: ETH `m/44'/60'/0'/0/0`, TRON `m/44'/195'/0'/0/0`, BTC testnet `m/84'/1'/0'/0/0` (BIP84), verified with
public test vectors (`abandon … about`). **These paths must not change** — the Flutter app reuses them.

## 7. Demo implementations

| Feature | Behaviour |
|---|---|
| 🎭 Demo ledger | Balances and transfers in `localStorage` / `AsyncStorage`, random tx hashes, 2.5 s fake confirmation |
| 🎭 Buy / sell | Quote (2.5 % provider fee, limits, 30 s TTL), no payment; credits demo ledger |
| 🎭 Swap | Price-based quote, 0.5 % fee, demo ledger only |
| 🎭 Demo prices / chart | Synthetic series only when CoinGecko is unavailable **and** mode is DEMO (labelled) |
| 🎭 Two-phone page | Animated coin flight between iframes, shared ledger |

Demo operations are gated by `isDemo()` and carry a permanent "DEMO BALANCE · NO BLOCKCHAIN" banner. Outside DEMO the
integrations return `NOT_CONFIGURED`.

## 8. Security-related functionality

✅ BIP39 24-word generation with CSPRNG check · ✅ phrase only in `expo-secure-store`
(`WHEN_UNLOCKED_THIS_DEVICE_ONLY`) · ✅ keys derived per signature and wiped · ✅ PIN = scrypt(N=2^14,r=8,p=1) with
constant-time compare and lockouts (5 → 1 min, 10 → 15 min) · ✅ biometric UI gate · ✅ auto-lock + app-switcher
cover · ✅ screenshot blocking on phrase screens · ✅ address checksum validation, wrong-network detection,
address-poisoning (lookalike) warning · ✅ redacting logger, no `console.*` · ✅ PRODUCTION mode blocked by
`productionBlockers()`.

Known weaknesses (carried into `docs/SECURITY.md`):

| Risk | Severity |
|---|---|
| PIN/biometrics do not encrypt the phrase; any code in-process can read it | High for production |
| Web build stores the phrase in `localStorage` in plain text | High (web is test-only) |
| API keys for Etherscan / TronGrid / CoinGecko are `EXPO_PUBLIC_*` → shipped inside the client bundle | Medium |
| PIN lockout uses wall-clock time | Medium |
| iOS Keychain survives reinstall | Medium (product decision) |
| JS strings holding the phrase cannot be wiped | Low–medium |

## 9. Existing web functionality

The web surface is **a web build of the mobile app** plus **a demo page**. It is not a public website, merchant
dashboard or admin dashboard.

Routes that existed: `/` (redirects to `/demo.html` unless `?single=1` or `?device=`), `/demo.html`, `/?single=1`,
and every Expo Router route rendered client-side (`/welcome`, `/send/...`, …).

### Baseline performance (measured, not estimated)

Measured on 2026-12-18 with Lighthouse 12.8.2, Chrome 159 headless, against `expo export --platform web` served by
Python's `http.server` on `127.0.0.1` (no compression — same server is used for the "after" measurement).
Single app: median of 3 runs; demo page: 1 run.

| Page | Preset | Perf | LCP | FCP | TBT | CLS | Transfer |
|---|---|---|---|---|---|---|---|
| `/?single=1` | desktop | 66 | 5.1 s | 1.7 s | 28 ms | 0.006 | 5,459 KB |
| `/?single=1` | mobile | 44 | 30.9 s | 10.1 s | 488 ms | 0.010 | 5,459 KB |
| `/` (two-phone demo) | desktop | 57 | 5.7 s | 3.2 s | 120 ms | 0.008 | 6,491 KB |
| `/` (two-phone demo) | mobile | 30 | 26.3 s | 11.9 s | 1,438 ms | 0.026 | 6,485 KB |

Bottlenecks found:

1. **Bundle size.** `__common` chunk 2.65 MB (707 KB gzip) + entry 1.15 MB. It contains `react-native-web`,
   Reanimated + worklets, `ethers` (full), `@scure/btc-signer`, i18n for 4 languages and every shared component.
2. **Everything renders client-side**; the first meaningful paint needs the whole bundle, fonts and i18n.
3. **The landing URL `/` loads the bundle twice** (two iframes) after a `location.replace` redirect.
4. **Fonts are TTF** (≈ 300 KB each, 4 weights) and block text rendering on the app.
5. **Demo page backdrop** animates three 380–620 px `filter: blur(90px)` layers continuously — expensive on GPUs of
   low-end devices.
6. No SEO metadata for public pages (there were none), `lang="ru"` hard-coded on the demo page.

## 10. Dependency audit

Packages with no direct import (all are framework peers and **are needed** by Expo): `@expo/metro-runtime`,
`expo-linking`, `expo-system-ui`, `react-dom`, `react-native-screens`, `react-native-web`, `react-native-worklets`.
No dead application dependency was found. Heavy dependencies: `ethers` (used only for EIP-1559 signing / RPC) and
`react-native-reanimated`.

## 11. Duplicated code

- Address equality / lookalike logic duplicated in `src/core/validate.ts` and `src/store/contacts.ts`.
- Theme colours duplicated between `src/ui/theme.ts` and CSS variables in `public/demo.html`.
- Scrollbar CSS duplicated between `public/demo.html` and `src/ui/webScrollbar.ts` (uncommitted change).
- Fonts duplicated in `assets/fonts` and `public/fonts`.

## 12. Tests at audit time

`npm test`: 17 suites, **116 tests passed**; `tsc --noEmit`: clean (executed 2026-12-18 on this machine).

## 13. Conclusions that drive the migration

1. The crypto core is sound and test-vector-backed; the Flutter port must reproduce **byte-identical** addresses and
   signatures (cross-checked against the TypeScript implementation).
2. Chain API keys must move server-side (FastAPI), clients must not ship secrets.
3. The browser must stop holding recovery phrases: the new web app is a companion dashboard (account, watch-only
   portfolio, payment requests, merchant console, notifications) — signing stays on the phone.
4. Demo / testnet / production separation must exist on the server too (records carry `mode`; demo records are never
   `confirmed`).
5. The legacy Expo app stays runnable until the Flutter app is verified on devices (it also powers the two-phone demo).
