# MONVEX security model

Status: **pre-production.** Nothing in this repository has had an external security review; the internal one is in [`SECURITY_AUDIT.md`](SECURITY_AUDIT.md), and [`THREAT_MODEL.md`](THREAT_MODEL.md) lists who might attack. PRODUCTION
mode is disabled in the app (`productionReady = false`) and refused by the API unless four
operator flags are set. This document describes what the code does today and where it falls short.
The previous Expo-era document is kept at [`legacy/SECURITY_expo_ru.md`](legacy/SECURITY_expo_ru.md).

## 1. Principles

| Rule | Where it is enforced |
| --- | --- |
| The recovery phrase and private keys never leave the phone | `apps/mobile/lib/core/security/vault.dart`, `core/crypto/*`. The API has no field that could carry a key or phrase (`TransactionCreate` uses `extra=forbid`) |
| Transactions are signed on the device | `core/crypto/eth_signer.dart`, `core/crypto/tron_tx.dart`; the backend has no signing code |
| The server never trusts a client report | `apps/backend/app/modules/transactions/service.py`: a report stays `pending` until the server reads the chain itself |
| Test and demo value is never presented as real money | Mode banner on every screen, `DEMO`/`TESTNET` labels, `NOT_CONFIGURED` for missing integrations |
| No secrets in the app or web bundle | Mobile: only `MONVEX_API_URL` (public). Web: only `NEXT_PUBLIC_API_URL`, `NEXT_PUBLIC_SITE_URL`. Chain providers are keyless public endpoints |

## 2. Wallet keys (mobile)

### Generation and derivation

- New phrases are 24 BIP-39 words (256-bit entropy) from `Random.secure()`, the platform CSPRNG.
  Import accepts 12 or 24 words, checked word by word and by BIP-39 checksum.
- Derivation paths are fixed and must never change, or existing wallets become unreachable:

  | Chain | Path | Address type |
  | --- | --- | --- |
  | Ethereum Sepolia | `m/44'/60'/0'/0/0` | EIP-55 checksummed |
  | TRON Nile | `m/44'/195'/0'/0/0` | Base58Check `T…` |
  | Bitcoin Testnet4 | `m/84'/1'/0'/0/0` | BIP-84 P2WPKH `tb1q…` |

- The paths and addresses match the legacy Expo app byte for byte. `tools/vectors/generate.mjs` produces
  reference values with the legacy libraries (ethers, @scure, @noble), and
  `apps/mobile/test/crypto_vectors_test.dart` checks seed, keys, addresses, an EIP-1559 signed
  transaction, a TRON signature and `personal_sign` against them.
- No custom cryptography: BIP-39/32, secp256k1, Keccak-256, SHA-256, scrypt and AES-GCM come from
  `blockchain_utils`. The only hand-written encoder is RLP (a serialisation format, not cryptography),
  covered by the byte-exact EIP-1559 vector.

### Storage at rest

- The phrase is encrypted with **AES-256-GCM**. The key is derived from the 6-digit PIN with
  **scrypt (N = 2¹⁴, r = 8, p = 1)** and a random 16-byte salt; the envelope version string is the
  associated data, so a tampered envelope fails to decrypt. The scrypt output is checked against
  the legacy implementation (`pinKdf` vector).
- The envelope is stored with `flutter_secure_storage`: Android Keystore-backed encrypted storage
  (`resetOnError: false`, so a keystore problem never silently wipes the wallet) and the iOS Keychain
  with `unlocked_this_device`, not synchronised to iCloud. `android:allowBackup="false"`.
- The phrase is never written in plain text. The widget test
  `test/app_flow_test.dart` checks that neither secure storage nor preferences contain any phrase word
  after a wallet is imported.
- The legacy app's plain-text key `vault.mnemonic.v1` is **not** read. Existing users restore with
  their phrase (documented in the app).

### PIN and lockout

- PINs that are one repeated digit, a straight run (123456, 987654) or on a short common list are
  refused.
- 5 wrong PINs lock entry for 1 minute, 10 for 15 minutes, 15 for 1 hour, 20 and more for 24 hours.
  Counters live in secure storage. An attempt is counted before the key is derived, so closing the app
  gives no free guess, and attempts run one at a time.
- While the app is running a lock also has to run out on a timer that the phone's settings cannot change.
  A clock that was moved back starts the lock again.

**Limitations (honest):**

- A 6-digit PIN has 10⁶ values. scrypt makes each guess cost tens of milliseconds on a phone, but
  an attacker who extracts the envelope from the device (root/jailbreak, forensic tools, malware
  with storage access) can brute-force it offline in hours on dedicated hardware. Protection
  therefore rests on the platform keeping secure storage private.
- The lockout is enforced by the app; it is not a hardware counter. After the app is restarted it trusts
  the device clock, so moving the clock forward can shorten it.
- Phrases are Dart `String`s while in use. Dart cannot overwrite strings in memory; derived key bytes
  are wiped after use (`wipe`) but the garbage collector may leave copies. This is best effort.

### Biometrics

- Biometrics open the wallet because the operating system releases the PIN-derived key only after a
  match, not because the app asked and got "yes" (`BiometricKeyStore` in `secure_store.dart`):
  - **Android 9+:** the key is encrypted under a Keystore key that needs a strong (class 3) biometric for
    every use. Older versions use the PIN.
  - **iOS:** a Keychain item with `biometryCurrentSet`, this device only. The Secure Enclave is requested.
- A newly enrolled finger or face invalidates the key. The app then asks for the PIN.
- The PIN always works, and biometrics never replace the encryption.
- **Not verified on a phone.** Whether the key really sits in hardware depends on the device and is not
  checked by the app, so it promises no hardware protection. It stays a PRODUCTION blocker
  (`keyProtection`) until it is tried on real devices.

## 3. Before a transaction is signed

Every send goes through these checks; any failure stops before the key is derived or used.

1. **Asset and network:** `assertSendable` requires the asset to be sendable in the current mode
   (BTC is receive-only; Sepolia USDT exists only in DEMO) and the recipient to be a valid address of
   the asset's own chain, in normalised form, so coins cannot go out on the wrong network.
2. **Address input:** EIP-55 checksum enforced for mixed-case Ethereum addresses; Base58Check for
   TRON; bech32 `tb1` only for Bitcoin (mainnet `bc1`/`1`/`3` are rejected as the wrong network).
   An address that is valid on another chain gets an explicit "wrong network" error.
3. **Payment links and QR codes:** EIP-681 with a chain id other than Sepolia is rejected; EIP-681
   function calls (`ethereum:<token>/transfer?…`) are rejected instead of treating the token contract
   as the recipient (the legacy app did); payment requests from the API must be open, unexpired,
   created in the current mode, and point to a valid address of a sendable asset.
4. **Address poisoning:** a recipient that shares the first and last characters with a past
   recipient but differs shows a warning that must be acknowledged; incoming USDT below 0.1 is hidden
   as likely spam.
5. **Confirmation screen:** what is being signed, asset, network, full recipient, amount, maximum fee and
   total; notices for self-sends, TRON account activation fees and an earlier transfer whose result is still
   unknown. The app signs only coin transfers and TRC-20 `transfer`: token approvals are impossible.
6. **Authorisation:** PIN (or biometrics) decrypts the phrase only for the duration of the send.
7. **Key check:** the address derived from the key must equal the wallet's address.
8. **Ethereum:** the RPC's `eth_chainId` must be 11155111; balance must cover amount + maximum fee;
   the hash returned by the node must equal the locally computed hash (`BROADCAST_MISMATCH`
   otherwise). RPC failover happens only on transport errors, never on a node's answer.
9. **TRON:** the unsigned transaction built by TronGrid is decoded from protobuf and checked before
   signing: transaction id = SHA-256 of the raw data, exactly one contract of the expected type, owner,
   recipient, amount (or TRC-20 `transfer` call data and contract), no call value, fee limit and
   expiration within bounds (`verifyUnsignedTronTx`, tested in `test/tron_tx_test.dart`).

Pending and failed transactions: a broadcast transaction is shown as pending until the chain reports
a receipt; failures are shown as failed. Nothing is marked complete on the client's word.

If the connection breaks while sending, the transaction may or may not be on the network. The app says
exactly that, offers no "try again", and keeps looking for the transaction. An Ethereum transfer that never
appears stays "checking"; a TRON one is marked failed once it has expired on the network.

## 4. Screen privacy

- Android: recovery-phrase screens set `FLAG_SECURE` (no screenshots or screen recording).
- iOS has no equivalent API. The app covers its content with a plain screen whenever it is inactive
  or in the background, so the app switcher snapshot shows no balances or phrase (same on Android).
- Auto-lock after 0, 1 or 5 minutes in the background (default 1 minute), and after the same time without a
  touch (at least one minute); "Lock now" in the settings; "hide balances on launch".

## 5. Network and providers

- Chain access uses public, keyless endpoints (publicnode/dRPC/rpc.sepolia.org, nile.trongrid.io,
  mempool.space testnet4, Blockscout). No TronGrid or Etherscan key ships in the app.
- TLS is the platform default. **No certificate pinning** (limitation). A release build refuses a MONVEX API
  address without HTTPS.
- Public endpoints can lie about balances or history. They cannot make the app sign something other
  than what the user confirmed (checks above), but a malicious node can show wrong data.

## 6. Backend (`apps/backend`)

- Passwords: argon2id. Access tokens: short-lived JWT (15 minutes by default). Refresh tokens: 256-bit
  random, stored as SHA-256 hashes, rotated on every use. Every exchanged token is remembered, and using one
  again revokes the session (`REFRESH_TOKEN_REUSED`). For 10 seconds (`MONVEX_REFRESH_RETRY_SECONDS`) a
  repeat is allowed, because a reload or a lost connection can swallow the answer; the token from the lost
  answer is retired. Password hashing runs in its own threads. Merchant API keys are hashed the same way and shown once.
- Reporting a transaction, executing an exchange quote and creating a payment request (app and
  merchant API) require an `Idempotency-Key`; a replay with a different body is rejected
  (`409 IDEMPOTENCY_KEY_REUSED`); keys live 24 hours.
- Rate limits: 10/min on auth endpoints and 240/min elsewhere by default, per process unless
  `MONVEX_REDIS_URL` is set. Sign-in is also limited to 8 tries per account and address in 15 minutes and 50
  per account in an hour. IPv6 clients are counted by /64. Behind a proxy set
  `MONVEX_TRUSTED_PROXY_COUNT`, or every client looks like the proxy.
- One error format with a request id; internal errors never return stack traces.
- Security headers on every response (`nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`,
  `Permissions-Policy`, `COOP`; HSTS when `MONVEX_ENV` is staging or production); CORS allowlist.
- Modes: the `X-App-Mode` header must name an enabled mode; PRODUCTION is refused unless
  `MONVEX_PRODUCTION_*` flags confirm mainnet configuration, partners, security audit and legal
  approval.
- Transaction verification: reports are `pending` (or `simulated` in DEMO). Only the server's own chain
  read can mark one `confirmed`, and only if sender, recipient, asset and amount match and the network's
  confirmations are reached (Sepolia 3, Nile 19, Testnet4 1). Mismatches become `failed`.
- One transaction settles one payment request, and it must be newer than the request. A public submission
  cannot replace a transaction the network already knows.
- The server never signs transactions and never stores keys.
- staging/production settings refuse SQLite, JWT secrets shorter than 32 characters and CORS origins without
  HTTPS. The API docs pages are off in production.

## 7. Web (`apps/web`)

- Static export; only `NEXT_PUBLIC_API_URL` and `NEXT_PUBLIC_SITE_URL` are read, both public.
- The web app creates no wallets and handles no keys. Payment pages show a request from the API and
  hand off to a wallet.
- Dashboard sessions: the access token is kept in memory only; the rotating refresh token is kept in
  `sessionStorage` (survives a reload, not closing the tab, not shared between tabs). Script running
  on the site's origin could read it. A backend-for-frontend with `httpOnly` cookies would remove that
  exposure and is not implemented.
- Every built page carries a Content-Security-Policy that allows only our own script files and the page's own
  inline scripts, each by its SHA-256 hash (`apps/web/scripts/postexport.mjs`). An injected `<script>` or
  `onclick=` does not run. Requests can go only to the site and the API. Inline styles are allowed, because
  React writes them.
- The headers a page cannot set for itself (HSTS, `frame-ancestors`, `nosniff`, `Permissions-Policy`) are ready
  in `out/_headers` for Netlify and Cloudflare Pages, and in `apps/web/deploy/nginx.conf`. **They protect
  nothing until a host uses them**, and no host is configured.

## 8. Known gaps and PRODUCTION blockers

| Gap | Status |
| --- | --- |
| Biometric key held by the system | Implemented, **not verified on a phone** (`keyProtection` blocker) |
| External security audit | Not done (`securityAudit` blocker) |
| Mainnet configuration and reliable RPC providers | Not done (`mainnetConfig` blocker) |
| Licensed partners for buy/sell/exchange, bank payments, Apple Pay / Google Pay | Not connected; screens show `NOT_CONFIGURED` outside DEMO |
| Official bundle id / package (`com.monvex.monvex` is a placeholder) | Not done (`bundleId` blocker) |
| Legal review and licences | Not done (`legal` blocker) |
| Certificate pinning, root/jailbreak detection | Not implemented |
| BTC sending (UTXO selection, PSBT signing) | Not implemented; BTC is receive-only |
| Android/iOS release builds, signing, store review | Not built in this environment (no Android SDK / Xcode) |
| Web hosting security headers | Ready in the repository, no host yet |
| `httpOnly`-cookie sessions (BFF) for the dashboard | Not implemented |
| Second factor and e-mail confirmation for accounts | Not implemented (no mail provider) |
| Vulnerability disclosure contact | Not set up; add one before any public release |

## 9. Reporting

There is no public disclosure channel yet. Until one exists, report issues privately to the
repository owner and do not open public issues for vulnerabilities.
