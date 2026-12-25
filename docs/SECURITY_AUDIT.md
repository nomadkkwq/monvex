# Security audit

An internal code review of the repository, done on 2026-12-22 by reading the code, running the test suites and scanning dependencies. It is **not** an independent audit or a penetration test, and it does not make MONVEX ready for real funds. See [PRODUCTION_READINESS.md](PRODUCTION_READINESS.md).

**Scope:** `apps/mobile` (Flutter), `apps/backend` (FastAPI), `apps/web` (Next.js), CI. The legacy Expo app was only scanned for vulnerable dependencies.

**Not covered:** behaviour on a physical iPhone or Android phone, the deployed infrastructure (there is none), and the blockchain providers themselves.

**Severity:** High = money or key material can be lost or misused in a realistic case. Medium = a control is weaker than it looks. Low = hardening.

## Mobile

| ID | Severity | Finding | Status |
|---|---|---|---|
| M1 | High | The key released by biometrics was kept in ordinary secure storage. Only an app-level prompt stood in front of it, so code running inside the app could read it without a fingerprint or face | Fixed, not tried on a phone. The system releases the key only after a biometric match: a Keystore key that needs a strong biometric for every use (Android 9+), or a Keychain item bound to the enrolled biometrics (iOS) |
| M2 | Medium | A wrong PIN was counted only after the slow key derivation. Killing the app in between avoided the count, and parallel attempts could share one count | Fixed. The attempt is saved before the key derivation, and attempts run one at a time |
| M3 | Medium | The wallet locked only after returning from the background. A phone left unlocked on a table stayed open | Fixed. The app also locks after the chosen time without a touch, at least one minute. "Lock now" is in the settings |
| M4 | Medium | The PIN lock never grew past 15 minutes and trusted the phone's clock, which can be moved forward | Fixed, with a rest. Locks grow to 1 min, 15 min, 1 h and 24 h. Moving the clock does not help while the app is running; after a restart of the app the phone's clock is trusted again |
| M5 | High | A timeout while broadcasting was shown as "failed" with a retry button. The first transaction could already be on the network, so a retry could pay twice | Fixed. The result is "unknown": there is no retry button, the app keeps looking for the transaction, and a new send to the same place shows a warning |
| M6 | Medium | Status polling overwrote the list of sent transactions with an older copy, which could lose a transaction sent during the poll | Fixed. Polling changes single records instead of writing back the whole list |
| M7 | Medium | A release build accepted an `http://` API address | Fixed. A release build refuses an API address without HTTPS |
| M8 | Low | Nothing explained contract calls. The app only signs coin transfers and TRC-20 `transfer`, but this was not enforced in one place or shown to the user | Fixed. The confirmation screen says what is signed. Other contract calls, token approvals included, cannot be signed |

## Backend

| ID | Severity | Finding | Status |
|---|---|---|---|
| B1 | High | One on-chain payment could settle several payment requests: nothing tied a transaction hash to a single request, and a transaction older than the request was accepted | Fixed. One transaction settles one request (a database rule), and it must be newer than the request |
| B2 | High | Anyone with the public link could replace the transaction being verified, so a stranger could keep a real payment from being recognised | Fixed. A public submission cannot replace a transaction the network knows (`409 PAYMENT_ALREADY_SUBMITTED`), and one that does not pay leaves the request open |
| B3 | Medium | Logins were limited per IP address only, not per account. Password guessing from many addresses was not slowed down | Fixed. 8 tries per account and address in 15 minutes, 50 per account in an hour |
| B4 | Medium | Password hashing ran on the event loop. 12 parallel logins stopped the whole API for up to 715 ms (measured) | Fixed. Hashing runs in 4 threads; the longest stall is now 45 ms |
| B5 | Medium | Two parallel refreshes with one token could both succeed. Only the last replaced token was remembered, so reuse of an older stolen token went unnoticed | Fixed. The row is locked during a refresh and every exchanged token is remembered. A repeat within 10 seconds is allowed, because the answer may have been lost; the token from the lost answer stops working |
| B6 | Medium | Behind a proxy the first `X-Forwarded-For` value was trusted. A client can write that value, and so escape rate limits | Fixed. Only the entry written by our own proxy is used (`MONVEX_TRUSTED_PROXY_COUNT`) |
| B7 | Low | The in-memory rate limiter never forgot old keys, so memory grew without limit | Fixed. Expired keys are swept |
| B8 | Medium | The poller took any 50 open requests. With more than 50 unpaid ones, submitted payments could wait forever | Fixed. Submitted payments and overdue requests have separate queues, oldest first |
| B9 | Low | API docs stayed public in production by default, and nothing checked that production CORS origins use HTTPS | Fixed. Docs are off in production, and staging and production refuse to start with `http://` origins |

## Web

| ID | Severity | Finding | Status |
|---|---|---|---|
| W1 | Medium | The content security policy allowed any inline script, so it would not stop an injected one | Fixed. Only our own scripts run, each allowed by its hash. All pages were opened in Chrome without a violation |
| W2 | Low | No ready security headers for hosting. `frame-ancestors` and HSTS cannot be set from a page | Fixed in the repository: `out/_headers` and `deploy/nginx.conf`. They take effect only on a host that uses them |
| W3 | Low | The refresh token is in `sessionStorage`, readable by script on the same origin | Accepted for now. Closing it needs a server part for the website that keeps the token in an `HttpOnly` cookie |

## Found while testing the fixes

| ID | Severity | Finding | Status |
|---|---|---|---|
| F1 | Medium | Reloading the dashboard during a refresh signed the user out, because the browser never got the new token. A phone with a weak connection had the same problem | Fixed (see B5) |
| F2 | Low | Two events at the same moment could fail on a duplicate notification | Fixed |
| F3 | Low | In the web dashboard, cancelling a request or revoking an API key happened on one click, with no way back | Fixed: a confirmation dialog |
| F4 | Low | The dashboard total silently left out addresses that failed to load | Fixed: the page says the total is incomplete |

Tests for these findings are in `apps/backend/tests/test_hardening.py`, `apps/mobile/test/vault_test.dart`, `send_safety_test.dart`, `eth_client_test.dart` and `state_test.dart`.

## Found in the technical audit, 2026-12-25

T1–T7 have tests that fail on the old code. T9 and T10 were checked by running them; T8 was found and fixed by reading the code.

| ID | Severity | Finding | Status |
|---|---|---|---|
| T1 | High | The check of a TRON transaction built by a node read only the first of repeated fields, while the network uses the last. A dishonest node could show one recipient or amount and have another signed. Both apps were affected | Fixed: repeated and unknown fields are refused on every level |
| T2 | Medium | Parallel requests: one swap quote ran six times (DEMO only), a request could be both paid and cancelled, and the limits on wallets and API keys could be passed | Fixed with row locks |
| T3 | Medium | 45 of 142 malformed requests ended in an internal error (zero bytes, deep JSON, odd cursors, signatures) | Fixed: all are answered as client errors |
| T4 | Medium | The guard against recovery phrases and keys did not look into `DELETE` bodies and bodies without a content type. They were refused by validation only | Fixed |
| T5 | Medium | One record that could not be processed stopped the transaction poller for good | Fixed: records are processed one by one |
| T6 | Medium | The general rate limit was a setting that nothing used | Fixed: applied to everything except the health checks |
| T7 | Low | The push token stayed after sign-out and account deletion | Fixed |
| T8 | Low | After an expired session the browser kept the data of the previous user in memory | Fixed |
| T9 | Low | `%` in the admin search matched every user | Fixed |
| T10 | Low | The test suite deletes all tables of the database it is given, without asking which one it is | Fixed: the name must contain `test` |

Tests: `apps/backend/tests/test_robustness.py`, `apps/mobile/test/tron_tx_test.dart`, `account_link_test.dart`, `apps/web/tests/session.test.tsx`, `__tests__/tron.test.ts`.

## Checked and found sound

- Recovery phrases and private keys are created, stored and used only on the phone. The API rejects any request that contains such a field, before a handler runs.
- The phrase is encrypted with AES-256-GCM under a key made from the PIN with scrypt. No home-made cryptography.
- TRON transactions built by the node are decoded and compared with what the user approved before signing. The Ethereum chain ID is checked before signing.
- SQL goes through SQLAlchemy with bound parameters. No string-built queries.
- Every private endpoint checks the owner. Database rules prevent a demo record from becoming a real paid one.
- Logs remove phrases, 64-character hex strings, tokens and passwords.
- Passwords use Argon2id.

## Dependency and secret scan, 2026-12-22

| Part | Tool | Result |
|---|---|---|
| Backend | pip-audit, 84 packages | No known vulnerabilities |
| Web | npm audit | 0 vulnerabilities |
| Mobile | OSV database, 99 Dart packages | 0 vulnerabilities (2026-12-23) |
| Files in the repository | detect-secrets | 70 finds, all test values, public contract addresses, interface texts or local passwords (2026-12-25) |
| Git history | search for known key formats and `.env` files | Nothing found (2026-12-23) |
| Legacy Expo app | npm audit, runtime packages | 9 (4 high, 5 moderate) on 2026-12-25 |

CI repeats these scans on every change and once a week (`.github/workflows/ci.yml`, job `scan`). The run for `daaec38` passed on GitHub.

The legacy findings come from two places: Expo's build tools (`minimatch`, `css-what`, `domutils`), and `ws` inside `ethers`. The app talks to nodes over HTTP and opens no WebSocket. The fixes need a major Expo upgrade, which is not worth it for an app that is being replaced. Do not publish the legacy app.
