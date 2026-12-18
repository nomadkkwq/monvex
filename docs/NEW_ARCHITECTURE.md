# MONVEX — Target Architecture

Status: being implemented on branch `migration/monvex-platform`. What is done and verified is tracked in
`docs/MIGRATION_STATUS.md`; this document describes the design.

## 1. Repository layout

```
MONVEX/
├── apps/
│   ├── mobile/          Flutter app (Android + iOS) — the non-custodial wallet
│   ├── backend/         FastAPI + SQLAlchemy + Alembic + PostgreSQL
│   └── web/             Next.js (App Router, static export) — marketing site + account/merchant dashboard
├── docs/                Audit, mapping, architecture, API, security, migration status, performance
├── infrastructure/      docker-compose (PostgreSQL, Redis, backend, web), Dockerfiles, CI workflow
├── tools/               One-off migration scripts (i18n conversion, test-vector generation)
├── (root Expo app)      Legacy implementation: app/, src/, public/, __tests__/ … kept runnable until the
│                        Flutter app is verified on devices (see §8)
├── .env.example
└── README.md
```

## 2. System context

```
┌──────────────┐  HTTPS /v1 (JWT)  ┌─────────────────────┐      ┌────────────┐
│ Flutter app  │──────────────────►│  FastAPI backend    │─────►│ PostgreSQL │
│ keys + signing│                  │  (stateless pods)   │─────►│ Redis (opt)│
└──────┬───────┘                   └───┬───────┬─────────┘      └────────────┘
       │ signed tx broadcast           │       │ server-side API keys
       │ (public testnet RPC)          │       ▼
       ▼                               │  ┌──────────────────────────────┐
┌──────────────┐                       │  │ Chain RPC / indexers         │
│ Sepolia/Nile │◄──────────────────────┘  │ (web3.py, TronGrid, Esplora) │
│ Testnet4     │   status verification    │ Market data (CoinGecko)      │
└──────────────┘                          └──────────────────────────────┘
┌──────────────┐  HTTPS /v1 (JWT, httpOnly-free bearer in memory)
│ Next.js web  │───────────────► same FastAPI backend
│ (no secrets, │
│  no seeds)   │
└──────────────┘
```

### Custody boundary (non-negotiable)

| Data | Device (Flutter) | Backend | Web |
|---|---|---|---|
| Recovery phrase, private keys, PIN | ✅ only here (secure storage) | ❌ never — requests containing such fields are rejected (`400 FORBIDDEN_FIELD`) and audited | ❌ never |
| Transaction signing | ✅ | ❌ | ❌ |
| Public addresses | ✅ | ✅ (opt-in wallet metadata, ownership proven by signature) | ✅ display |
| Transaction records | cache | ✅ status verified on-chain by the server | display |
| Chain / market API keys | ❌ | ✅ server-side env only | ❌ |

## 3. Environments

| Mode | Balances | Operations | Server records |
|---|---|---|---|
| `DEMO` | Simulated ledger on the device, labelled | Simulated transfer / buy / sell / swap | `mode=DEMO`, status `simulated`; never `confirmed` |
| `TESTNET` | Real Sepolia / Nile / Testnet4 balances | Real testnet transfers, real confirmation tracking; buy/sell/swap `NOT_CONFIGURED` | `mode=TESTNET`; `confirmed` only after on-chain verification |
| `PRODUCTION` | Mainnet | **Disabled.** Both clients and the server refuse it while any blocker is open (mainnet config, licensed partners, key protection, security audit, legal approval, official bundle id) | Rejected with `403 MODE_DISABLED` |

Clients send `X-App-Mode`; the server checks it against `MONVEX_ENABLED_MODES` and the production blockers.

## 4. Backend (apps/backend)

FastAPI, Pydantic v2, SQLAlchemy 2 (async, asyncpg), Alembic, PostgreSQL. Layers:

```
app/
├── core/          config, security (argon2id, JWT), errors, logging (redaction), middleware
│                  (request id, security headers, body guard), rate limiting, idempotency, pagination, modes
├── db/            engine/session, custom column types (base-unit integers as NUMERIC(78,0)), ORM models
├── domain/        pure logic: address validation (ETH EIP-55, TRON base58check, BTC bech32/bech32m),
│                  amounts, payment URIs, status state machines — no I/O, unit-tested
├── integrations/  blockchain (EVM via web3.py, TRON via TronGrid HTTP, Bitcoin via Esplora HTTP, demo),
│                  market data (CoinGecko, demo), exchange / ramp (NOT_CONFIGURED + demo)
├── modules/       auth, users (profile), wallets (metadata), assets (networks + assets), transactions,
│                  blockchain, market_data, exchange, payment_requests, merchants, notifications,
│                  admin, audit, security, system — each with router / schemas / service
└── main.py        app factory, lifespan (optional tx-status poller), OpenAPI
```

Key rules:
- **Idempotency** — every money-related `POST` requires `Idempotency-Key`; stored with a request hash; replay
  returns the stored response, a different body returns `409 IDEMPOTENCY_KEY_REUSED`.
- **Status machines** — transactions: `pending → confirmed | failed | dropped`, demo: `simulated`; payment
  requests: `open → pending_verification → paid | expired | cancelled`. Every transition is written to an
  event table with its source (`client`, `chain_verifier`, `system`). Only the chain verifier can produce
  `confirmed` / `paid`.
- **Errors** — `{"error": {"code", "message", "retryable", "request_id", "details"}}` for every failure.
- **Auth** — email + password (argon2id), access JWT (15 min, HS256, server secret), opaque refresh token
  (hashed at rest) with rotation and reuse detection (reuse revokes the whole session family).
- **Rate limits** — in-memory sliding window per instance; Redis backend when `MONVEX_REDIS_URL` is set.
- **Audit** — append-only `audit_events`; no update/delete API.

Library evaluation for blockchain access:

| Chain | Choice | Why |
|---|---|---|
| Ethereum | `web3.py` (AsyncWeb3) + `eth-account` | Maintained by the Ethereum Foundation ecosystem; used only for reads and signature recovery |
| TRON | Direct TronGrid HTTP via `httpx` | Only read endpoints are needed; TronPy is single-maintainer and adds a sync stack we do not need. TRON message signatures are verified with `eth-keys` (same secp256k1 recovery as Ethereum) |
| Bitcoin | Esplora REST (mempool.space-compatible) via `httpx` | No full node required for testnet reads; Bitcoin Core RPC can be added behind the same interface |

## 5. Mobile (apps/mobile)

Flutter, Riverpod, GoRouter, Dio, flutter_secure_storage, local_auth, json_serializable.

```
lib/
├── app/           MaterialApp.router, GoRouter (+ redirect guard), bootstrap
├── core/
│   ├── config/    networks & assets (same ids as legacy), build-time config (--dart-define)
│   ├── crypto/    BIP39, BIP32/44/84 derivation, address codecs/validation, amounts, payment URIs
│   ├── chains/    Ethereum (EIP-1559 build+sign), TRON (unsigned-tx protobuf verification + sign),
│   │              Bitcoin (read), demo ledger, chain service (mode-aware dispatcher)
│   ├── security/  vault (secure storage), PIN (scrypt), biometrics, auto-lock, redacting logger
│   ├── network/   Dio API client (auth refresh, request id, mode header, idempotency, retry for GET)
│   └── modes/     DEMO / TESTNET / PRODUCTION + production blockers
├── design/        tokens (colour, type, spacing, radius, elevation, motion) + component library
├── features/      onboarding, auth, dashboard, portfolio, assets, send, receive, scanner, transactions,
│                  swap, ramp, notifications, contacts, settings (security, profile, currency, language, mode)
└── l10n/          ARB files (en, ru, zh, ar) generated from the legacy i18n JSON
```

Crypto rules: derivation paths are identical to the legacy app; addresses and signatures are cross-checked against
vectors produced by the legacy TypeScript implementation (`tools/vectors/`).

## 6. Web (apps/web)

Next.js (App Router) with `output: 'export'` — every page is pre-rendered HTML; dashboard routes hydrate and talk to
the API. No server-side secrets exist in the web app; `NEXT_PUBLIC_API_URL` is the only variable.

| Route | Kind |
|---|---|
| `/` | Marketing landing (SEO metadata, Open Graph, JSON-LD) |
| `/security` | Public security model |
| `/pay?id=` | Public payment-request page (QR + address, verified status) |
| `/app/login`, `/app/register` | Account |
| `/app` | Overview: watch-only portfolio of the user's registered addresses |
| `/app/transactions` | Verified transaction records |
| `/app/payment-requests` | Create / list / cancel requests |
| `/app/merchant` | Merchant profile, API keys |
| `/app/notifications`, `/app/settings` | Notifications, profile & sessions |
| `/demo` | Explains and links the legacy two-phone demo (served by the Expo app) |

Performance techniques: static HTML, route-level code splitting, self-hosted subset WOFF2 fonts with
`font-display: swap` and size-adjusted fallbacks, CSS-only motion (transform/opacity) behind
`prefers-reduced-motion`, TanStack Query for request de-duplication and caching, skeleton states with reserved size
(no layout shift).

## 7. Shared API contract

`docs/API.md` (human-readable) + the live OpenAPI document at `/v1/openapi.json`. Both clients use the same error
envelope, cursor pagination (`?cursor=&limit=`), `X-Request-Id`, `X-App-Mode` and `Idempotency-Key` conventions.

## 8. Legacy Expo app

Kept in place and runnable (`npm run web`, `npm run demo`). It is the reference implementation for the Flutter port
and still powers the two-phone demo. Removal criteria: Flutter app verified on physical iOS and Android devices,
wallet migration path documented (users restore from their recovery phrase — the derivation paths are identical, so
the same addresses appear), demo replacement agreed.
