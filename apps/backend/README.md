# MONVEX API (FastAPI)

The account and coordination backend for the MONVEX non-custodial wallet. The mobile app and the web dashboard both talk to it.

- **What the server never sees:** recovery phrases, private keys or PINs. Request bodies containing `mnemonic`, `seed`, `privateKey`, `pin` and similar fields are rejected with `400 FORBIDDEN_FIELD` before any handler runs.
- **The server never signs or broadcasts.** Devices sign locally and broadcast themselves. They then report the transaction hash, and the server verifies the hash against the chain.
- **Records start unverified.** A reported transaction is `pending` until the server's chain verifier reaches the network's confirmation depth. A payment request is `open` / `pending_verification` until the same thing happens. Clients cannot set `confirmed` or `paid`. The database also enforces that DEMO records can only be `simulated`.

## Stack

| Area | Library |
|---|---|
| API | FastAPI 0.168, Pydantic 2, Starlette |
| Database | SQLAlchemy 2.1 (async), asyncpg, Alembic. PostgreSQL in every non-test environment |
| Auth | argon2id password hashes; 15-minute HS256 access JWT; opaque rotating refresh token, stored as SHA-256. Refresh-token reuse revokes the session |
| Chains (read only) | web3.py for Sepolia; httpx for TronGrid (Nile) and Esplora (Bitcoin testnet4) |
| Market data | CoinGecko with a cache; a synthetic provider is used only in DEMO and is labelled `synthetic` |
| Rate limits | In memory, or Redis when `MONVEX_REDIS_URL` is set |

## Run locally

```powershell
cd apps/backend
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements/dev.txt
copy .env.example .env    # then edit MONVEX_DATABASE_URL and MONVEX_JWT_SECRET
.venv\Scripts\alembic upgrade head
.venv\Scripts\python -m uvicorn main:app --reload --port 8000
```

- Interactive docs: http://localhost:8000/v1/docs
- OpenAPI JSON: http://localhost:8000/v1/openapi.json
- Create an administrator: `.venv\Scripts\python -m app.cli create-admin you@example.com`. The command prompts for the password, or reads `MONVEX_ADMIN_PASSWORD`.

## Modes

Every request names its financial environment in the `X-App-Mode` header. The default is `TESTNET`.

| Mode | Balances and transactions | Exchange / buy / sell |
|---|---|---|
| `DEMO` | Simulated and labelled (`simulated: true`); kept apart from testnet records | Simulated quotes, 0.5% swap fee |
| `TESTNET` | Real Sepolia, Nile and testnet4 data, verified on chain | `503 NOT_CONFIGURED` (no licensed partner) |
| `PRODUCTION` | `403 MODE_DISABLED` until mainnet configuration, licensed partners, a security audit and legal approval are all in place | — |

`GET /v1/system/integrations` reports each integration's real status. Today only `market_data` and `chain_verification` are `READY`, and only in TESTNET.

## Conventions

- **Errors:** every error uses one shape: `{"error": {"code", "message", "retryable", "request_id", "details"}}`.
- **Idempotency:** money-related POST requests need an `Idempotency-Key` header (8–64 characters `[A-Za-z0-9-_]`).
  - A repeated request returns the stored response with `Idempotent-Replayed: true`.
  - Reusing a key with a different body returns `409`.
- **Pagination:** cursor based, `?cursor=&limit=` → `{items, next_cursor}`.
- **Amounts:** integers in base units, sent as strings. Display amounts are decimal strings. Floats are never used.

## Quality checks

These commands were run on 2026-12-25 with the results shown:

```powershell
.venv\Scripts\python -m pytest -q                       # 146 passed, 5 skipped (SQLite)
$env:MONVEX_TEST_DATABASE_URL="postgresql+asyncpg://postgres@localhost:5432/monvex_test"
.venv\Scripts\python -m pytest -q                       # 151 passed (PostgreSQL 18); the database name must contain "test"
.venv\Scripts\ruff check . ; .venv\Scripts\ruff format --check .   # clean
.venv\Scripts\mypy app                                  # strict: no issues in 73 files
.venv\Scripts\python -m coverage run -m pytest -q ; .venv\Scripts\python -m coverage report   # 88 %
```

- `alembic upgrade head`, `alembic check`, `downgrade base` and a second `upgrade head` were run against PostgreSQL 18.
- A manual smoke run against the live public endpoints (Sepolia RPC, TronGrid Nile, mempool.space testnet4, CoinGecko) returned real balances and prices.
- The test suite itself uses fakes for chains and market data, so it does not depend on the network.

## Layout

```
app/
  core/          settings, errors, security, middleware, rate limits, idempotency, pagination, deps
  db/            models, column types, session
  domain/        address validation, amounts, asset catalogue, payment URIs, status machine
  integrations/  blockchain (evm, tron, bitcoin, gateway), market data, integration registry
  modules/       auth, users, wallets, assets, transactions, payment_requests, merchants,
                 market_data, exchange, blockchain, notifications, admin, audit, system
  workers/       tx_poller (optional background re-verification)
migrations/      Alembic (0001_initial_schema seeds networks and assets)
tests/           pytest + httpx ASGI client; fakes for chains and market data
```

## Known limitations

- Rate limits are per process unless Redis is configured.
- The transaction poller runs inside the API process (`MONVEX_TX_POLLER_ENABLED`). In production, run it as a separate worker.
- Push delivery (APNs/FCM), KYC, fiat on- and off-ramps, card payments, Apple Pay, Google Pay, bank transfers and real exchange routing are **not implemented**. They report `NOT_CONFIGURED`.
- Bitcoin address ownership is not proven by signature, because BIP-322 is not implemented. Bitcoin addresses are stored as `verified: false`.
