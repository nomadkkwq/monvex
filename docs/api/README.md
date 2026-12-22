# MONVEX API

FastAPI service in [`apps/backend`](../../apps/backend). The machine-readable contract is
[`openapi.json`](openapi.json) (OpenAPI 3.1, 61 operations), exported from the code:

```powershell
cd apps/backend; .venv\Scripts\python scripts/export_openapi.py
```

The web app generates its TypeScript types from that file (`apps/web`: `npm run gen:api`). With
`MONVEX_OPENAPI_ENABLED=true` a running server also serves `/docs` and `/openapi.json`.

## Basics

| Topic | Rule |
| --- | --- |
| Base URL | `https://<host>/v1` (local: `http://localhost:8000/v1`, Android emulator: `http://10.0.2.2:8000/v1`) |
| Format | JSON in and out. Amounts are strings in base units (wei, sun, satoshi, USDT 6 decimals) |
| Mode | `X-App-Mode: DEMO \| TESTNET \| PRODUCTION` on financial endpoints. Missing means TESTNET. A disabled mode returns `MODE_DISABLED`; PRODUCTION is refused while any production flag is false |
| Auth | `Authorization: Bearer <access token>` |
| Request id | Send `X-Request-Id` or the server assigns one; it is returned in the response header and in every error |
| Pagination | Lists return `{items, next_cursor}`; pass `?cursor=` for the next page |

## Errors

Every error has the same body:

```json
{
  "error": {
    "code": "INVALID_ADDRESS",
    "message": "Human-readable text (English)",
    "retryable": false,
    "request_id": "3f6c…",
    "details": {}
  }
}
```

Clients should branch on `code`, never on `message`. Common codes:

| Code | HTTP | Meaning |
| --- | --- | --- |
| `VALIDATION_ERROR` | 422 | Body or query failed validation; `details` lists fields |
| `UNAUTHORIZED`, `TOKEN_EXPIRED` | 401 | Missing/invalid access token, or expired (refresh and retry) |
| `INVALID_CREDENTIALS` / `EMAIL_TAKEN` / `WEAK_PASSWORD` | 401 / 409 / 422 | Sign-in and registration |
| `REFRESH_TOKEN_REUSED`, `INVALID_REFRESH_TOKEN`, `SESSION_EXPIRED` | 401 | Refresh failed; sign in again |
| `FORBIDDEN` | 403 | Authenticated but not allowed |
| `MODE_DISABLED` / `ASSET_NOT_AVAILABLE_IN_MODE` | 403 / 422 | Wrong environment for the request |
| `INVALID_ADDRESS`, `UNKNOWN_NETWORK`, `UNKNOWN_ASSET`, `INVALID_AMOUNT`, `INVALID_TX_HASH` | 422 | Bad chain data |
| `TX_ALREADY_RECORDED`, `INVALID_STATE` | 409 | State conflicts |
| `PAYMENT_ALREADY_SUBMITTED` | 409 | The network already knows the transaction submitted for this payment request; it cannot be replaced |
| `PAYMENT_REQUEST_MISMATCH` | 422 | The reported transaction does not match the payment request |
| `IDEMPOTENCY_KEY_REQUIRED`, `IDEMPOTENCY_KEY_INVALID` | 422 | Missing or malformed key |
| `IDEMPOTENCY_KEY_REUSED` / `IDEMPOTENCY_IN_PROGRESS` | 409 | Same key, different body / first request still running |
| `RATE_LIMITED` | 429 | Too many requests; `retryable: true` |
| `NOT_CONFIGURED` | 503 | An integration (partner, provider) is not connected. Never simulated outside DEMO |
| `PROVIDER_UNAVAILABLE` | 503 | An upstream (RPC, market data) failed; retry later |
| `INTERNAL_ERROR` | 500 | Unexpected; quote the `request_id` |

The full list is in `apps/backend/app/core/errors.py` and the module services.

## Authentication

1. `POST /auth/register` `{email, password (≥ 10), display_name?, device: {platform: ios|android|web, name?, app_version?}}`
   or `POST /auth/login` `{email, password, device?}` returns a token pair:
   `{token_type, access_token, access_token_expires_at, refresh_token, refresh_token_expires_at, session_id}`.
2. Access tokens last 15 minutes by default. On `401 TOKEN_EXPIRED`, call `POST /auth/refresh`
   `{refresh_token}` once and retry. Refresh tokens rotate on every use; presenting an old one
   revokes the session (`REFRESH_TOKEN_REUSED`). If the answer got lost, the same token may be sent again
   within 10 seconds; use only the pair from the last answer.
3. `POST /auth/logout` revokes the current session; `GET /auth/sessions` and
   `DELETE /auth/sessions/{id}` manage devices.

Auth endpoints are limited to 10 requests per minute per client; other endpoints to 240. Sign-in is also limited
per account: after 8 tries in 15 minutes from one address, or 50 in an hour from anywhere, it answers
`429 RATE_LIMITED` even with the right password.

An account is optional for the wallet: it adds notifications, transaction tracking and payment
requests. The API never receives seed phrases or private keys.

## Idempotency

`POST /transactions`, `POST /exchange/quotes/{id}/execute`, `POST /payment-requests` and
`POST /merchant-api/payment-requests` require `Idempotency-Key` (a UUID is fine). The first response
is stored for 24 hours; repeating the same key and body returns it again, the same key with another
body returns `409 IDEMPOTENCY_KEY_REUSED`.

## Transactions: reported, then verified

Wallets sign and broadcast on the device, then report the hash:

```http
POST /v1/transactions
Authorization: Bearer …
X-App-Mode: TESTNET
Idempotency-Key: 9b2f…

{"asset_id": "usdt-nile", "direction": "out", "from_address": "T…", "to_address": "T…",
 "amount": "1500000", "fee": "345000", "tx_hash": "…", "payment_request_id": "pr_…"}
```

The record starts as `pending` (`simulated` in DEMO). Only the server's own chain read
(`POST /transactions/{id}/verify`, or the background poller when `MONVEX_TX_POLLER_ENABLED=true`)
can make it `confirmed`, and only when the transaction succeeded, sender, recipient, asset and amount
match the report, and the required confirmations are reached (Ethereum Sepolia 3, TRON Nile 19,
Bitcoin Testnet4 1). A mismatch makes it `failed`; nothing is confirmed on the client's word.

## Networks and assets

`GET /networks` and `GET /assets` (per mode) return the catalogue. Ids used everywhere:

| Network id | Assets |
| --- | --- |
| `ethereum-sepolia` | `eth-sepolia`, `usdt-sepolia` (DEMO only: no Sepolia USDT contract is configured) |
| `tron-nile` | `trx-nile`, `usdt-nile` (contract `TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf`) |
| `bitcoin-testnet4` | `btc-testnet` |

## Market data

`GET /market/prices` returns `{assets: [{coingecko_id, prices: {usd: "…", …}, change_24h_pct}], source,
synthetic, as_of}`. `synthetic: true` means demo prices (CoinGecko unavailable in DEMO); clients must
label them. Testnet coins have no market value: prices are mainnet prices for estimates only.

## Payment requests and merchants

- A signed-in user creates a request (`POST /payment-requests`) for an asset, amount and receive
  address; it gets a public id `pr_…` and an expiry.
- Anyone can read it at `GET /public/payment-requests/{public_id}` (the web `/pay` page and the mobile
  scanner do). A payer's wallet reports the transaction with `payment_request_id`; the server marks
  the request paid only after verifying the chain.
- Merchants (`POST /merchants`) create API keys (shown once, stored hashed) and call
  `/merchant-api/payment-requests` with `X-API-Key`.

## Integrations

`GET /system/integrations` lists optional providers (on-ramp, off-ramp, swap, bank payments,
Apple Pay / Google Pay via a provider, push) with status `NOT_CONFIGURED` until a partner is
connected. Exchange endpoints run on the demo ledger in DEMO and return `NOT_CONFIGURED` elsewhere.
