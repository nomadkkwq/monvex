# MONVEX mobile (Flutter)

Non-custodial wallet for Android and iOS: Ethereum Sepolia (ETH), TRON Nile (TRX, USDT TRC-20) and
Bitcoin Testnet4 (receive only). Replaces the Expo app in the repository root; the Expo code stays
until this app has passed device testing.

| | |
| --- | --- |
| Stack | Flutter 3.50 / Dart 3.14, Riverpod 3, go_router 18, Dio, flutter_secure_storage, local_auth, mobile_scanner, blockchain_utils |
| Material | `package:material_ui/material_ui.dart` (`package:flutter/material.dart` is deprecated since Flutter 3.47) |
| Languages | English, Russian (complete); Chinese, Arabic (legacy strings; 62 new strings fall back to English) |
| Modes | TESTNET (default), DEMO (labelled demo ledger), PRODUCTION (disabled) |

## Run

```powershell
flutter pub get
copy config\dart_defines.example.json config\dart_defines.json   # optional: API address
flutter run --dart-define-from-file=config/dart_defines.json
```

`MONVEX_API_URL` is the only build setting. It is public (the API base URL); never put secrets in
dart defines, they are readable in the app binary. Without it the wallet works fully on testnets;
accounts, server notifications, transaction tracking and payment-request links are unavailable.

## Check

```powershell
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Last run in this repository: format clean, `flutter analyze` no issues, `flutter test` 125 passed.
Android and iOS builds were **not** run here (no Android SDK; iOS needs macOS/Xcode).

## Tests

| File | Covers |
| --- | --- |
| `test/crypto_vectors_test.dart` | BIP-39 seed, derivation paths, keys and addresses, EIP-1559 signing byte-exact, `personal_sign`, TRON signature, address validation; reference values from the legacy libraries (`tools/vectors/generate.mjs`) |
| `test/tron_tx_test.dart` | TronGrid unsigned-transaction verification (tampered recipient/amount/owner, hash mismatch, expiry, fee limit…) |
| `test/vault_test.dart` | scrypt vector, PIN rules, encryption at rest, lockouts, PIN change, biometrics key, tamper detection, erase |
| `test/eth_client_test.dart` | Chain-id check before signing, key/address check, balance check, broadcast hash check, RPC failover rules |
| `test/payment_uri_test.dart` | MONVEX/legacy links, EIP-681 restrictions, BIP-21, wrong-network rejection, web payment-request links |
| `test/demo_and_market_test.dart` | Exact amounts, demo ledger, swap/buy/sell quotes, Luhn, the pre-signing send guard |
| `test/state_test.dart` | Route guard, settings persistence (PRODUCTION never selectable), outbox, spam filter |
| `test/app_flow_test.dart` | Real app: import → PIN → dashboard; unlock with wrong/right PIN; DEMO send through confirm and PIN; TESTNET swap shows `NOT_CONFIGURED` |
| `test/screens_tour_test.dart` | Every screen rendered in English, Russian and Arabic (RTL) without layout errors |

## Structure

```
lib/
  app/        MaterialApp, router (session guard), lifecycle: auto-lock, privacy cover
  config/     assets and networks, modes, constants (RPCs, limits, faucets)
  core/
    crypto/   mnemonic, HD derivation, address checks, amounts, RLP, EIP-1559, TRON tx verification
    security/ vault (scrypt + AES-GCM), PIN policy, secure storage
    chain/    Ethereum, TRON, Bitcoin clients; testnet and demo backends
    demo/     demo ledger (local, labelled)
    market/   prices, demo quotes
    api/      MONVEX API client (refresh, idempotency, error envelope)
  state/      Riverpod providers: settings, session, balances, history, outbox, account
  features/   screens: onboarding, setup, auth, wallet, send/receive/scan, history, trade, settings
  ui/         theme, widgets, PIN pad, formatting
  l10n/       ARB files (generated from the legacy locales by tools/l10n/legacy_to_arb.py)
```

## Security

See [`docs/SECURITY.md`](../../docs/SECURITY.md). In short: the phrase is created and encrypted on the
phone, keys are derived only to sign and then wiped, every transaction is checked before signing, and
the server never receives secrets. With biometrics the system releases the key only after a match; this has
not been tried on a phone.

## Not done

BTC sending, certificate pinning, OS deep links (payment links open
from the in-app scanner only), push notifications, store builds and signing. Full list:
[`docs/MIGRATION_STATUS.md`](../../docs/MIGRATION_STATUS.md).
