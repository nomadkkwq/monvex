# MONVEX — Feature mapping (legacy Expo → new platform)

Every feature found in the audit ([`PROJECT_AUDIT.md`](PROJECT_AUDIT.md)) and where it lives now.
Checked against the code on 2026-12-19.

Status values:

- **done**: implemented, with automated tests where noted
- **partial**: implemented with gaps
- **not migrated**: still only in the legacy Expo app
- **kept**: deliberately left in the legacy app
- **N/C**: `NOT_CONFIGURED`, simulated only in DEMO and labelled

Paths: `M:` = `apps/mobile/lib/`, `B:` = `apps/backend/app/`, `W:` = `apps/web/src/`.
Android and iOS builds were not run (no Android SDK or Xcode here). Mobile "done" means it works in
Dart and widget tests, not on a device.

## Wallet core

| Legacy feature | Legacy location | New location | Status |
|---|---|---|---|
| BIP-39 24-word generation (CSPRNG) | `src/core/mnemonic.ts`, `random.ts` | `M: core/crypto/mnemonic.dart` | done (tests) |
| Import 12/24 words, word suggestions, checksum | `app/import.tsx` | `M: features/setup/setup_screens.dart` (`ImportScreen`) | done (widget test) |
| Verification quiz, new phrase after a mistake | `app/create/verify.tsx` | `M: features/setup/setup_screens.dart` (`SeedVerifyScreen`) | done |
| BIP-32/44/84 derivation, **same paths** | `src/core/derive.ts` | `M: core/crypto/hd_wallet.dart` | done (vectors from legacy libraries) |
| Address validation, wrong-network detection | `src/core/validate.ts` | `M: core/crypto/address_validation.dart`, `B: domain/addresses.py` | done (tests both) |
| Address-poisoning (lookalike) warning | `validate.ts` | `M: core/crypto/address_validation.dart`, send confirm sheet | done (tests) |
| Amounts in base units | `src/core/amount.ts` | `M: core/crypto/amount.dart`, `B: domain/amounts.py` | done (tests) |
| Payment links `monvex:pay`, legacy `qalqan:pay`, EIP-681, `tron:`, `bitcoin:` | `src/core/payment.ts` | `M: core/payment_uri.dart`, `B: domain/payment_uri.py` | done (tests; stricter, see below) |
| ETH EIP-1559 local signing and broadcast | `src/core/chains/eth.ts` | `M: core/crypto/eth_signer.dart`, `core/chain/eth_client.dart` | done (byte-exact vector; fake-RPC tests) |
| TRON unsigned-tx verification and local signing | `src/core/chains/tronTx.ts` | `M: core/crypto/tron_tx.dart`, `core/chain/tron_client.dart` | done (verifier tests) |
| TRON fees (energy, bandwidth, activation) | `src/core/chains/tron.ts` | `M: core/chain/tron_client.dart` | done (no network test) |
| BTC balance and history (receive only) | `src/core/chains/btc.ts` | `M: core/chain/btc_client.dart` | done (sending disabled, as in legacy) |
| Transaction status tracking | `getTxStatus` | `M: state/activity_state.dart` (outbox polling) + `B: modules/transactions` (server verification) | done |
| Balances per mode | `src/services/balances.ts` | `M: state/wallet_state.dart` (`balancesProvider`) | done |
| History + spam filter | `src/services/history.ts` | `M: core/chain/*`, `state/wallet_state.dart`, `features/history/` | done (spam filter tested) |
| Address book (contacts), "save recipient" | `app/contacts/*` | — | **not migrated** |

Deliberately stricter than legacy: EIP-681 with a non-Sepolia chain id and EIP-681 token calls are
rejected; BTC uses Testnet4 only (legacy fell back to testnet3, another chain); every recipient is
re-validated right before signing; the Ethereum RPC chain id is checked before signing.

## Security

| Legacy feature | New location | Status |
|---|---|---|
| Phrase only in secure storage | `M: core/security/vault.dart`: AES-256-GCM, scrypt PIN key, flutter_secure_storage (iOS `unlocked_this_device`, Android `resetOnError: false`) | done (tests). Legacy stored the phrase in plain secure storage; the old key is not read, users restore with the phrase |
| Keys derived per signature, wiped after use | `M: features/send/send_screens.dart` with `Vault.withMnemonic` | done (best effort: Dart strings cannot be wiped) |
| PIN rules, lockouts 5 → 1 min, 10 → 15 min, now also 15 → 1 h, 20 → 24 h | `M: core/security/pin_policy.dart`, `vault.dart` | done (tests) |
| Biometric unlock | `M: platform/device_security.dart` (local_auth), `vault.dart` | done (tests with a fake store): the system releases the key only after a biometric match. Not tried on a phone |
| Auto-lock and app-switcher cover | `M: app/app.dart` | done, also without a touch and by "Lock now" (logic; not tested on a device) |
| Screenshot blocking on phrase screens | `M: ui/common.dart` (`SecureScreenScope`) + Android `MainActivity` `FLAG_SECURE` | partial: Android only; iOS relies on the cover |
| Security event log | `M: state/activity_state.dart` (`securityLogProvider`), Settings → Security | done (local only; account events are audited by the server separately) |
| Redacting logger | `B: core/logging.py` | done in backend (tests). The mobile app has no logging, so there is nothing to redact |
| PRODUCTION blocked with blocker list | `M: config/app_mode.dart`, `features/settings` (`ModeScreen`), `B: core/modes.py` | done (tests) |
| Forgot PIN: delete wallet after typing a word | `M: features/auth/auth_screens.dart` (`DeleteWalletScreen`) | done |
| API keys in the client bundle (`EXPO_PUBLIC_*`) | Removed. Server-side keys only (`MONVEX_COINGECKO_API_KEY`, `MONVEX_TRONGRID_API_KEY`); the app uses keyless endpoints | done |

## Screens (Flutter, `M: features/…`)

| Legacy route | New screen | Status |
|---|---|---|
| boot / splash | `onboarding/onboarding_screens.dart` (`SplashScreen`) | done |
| `welcome` | `onboarding/onboarding_screens.dart` (`OnboardingScreen`, 3 slides) | done |
| `create/warning`, `create/seed`, `create/verify` | `setup/setup_screens.dart` | done |
| `import` | `setup/setup_screens.dart` (`ImportScreen`) | done |
| `pin/set`, `pin/confirm`, `biometrics` | `setup/setup_screens.dart` (`PinSetupScreen`, biometrics step) | done |
| `unlock` | `auth/auth_screens.dart` (`UnlockScreen`) | done (widget test) |
| — new: account sign-in / registration / profile | `auth/auth_screens.dart` (`AccountScreen`) | done: the name can be changed |
| `(tabs)/index` | `wallet/wallet_screens.dart` (`DashboardScreen`) | done |
| `(tabs)/analytics` | `wallet/wallet_screens.dart` (`PortfolioScreen`: allocation, 24h change) | partial: legacy cash-flow by week/month and categories not migrated |
| home price chart (1D/1W/1M/1Y) | `ui/price_chart.dart` on the home and asset screens; `W: components/price-chart.tsx` | done (tests). Needs the MONVEX API address |
| `(tabs)/history` | `history/history_screens.dart` (`HistoryScreen`: filters, day groups, hidden spam) | done |
| tx details sheet | `history/history_screens.dart` (`TxDetailsScreen`, server tracking status) | done |
| `asset/[id]` | `wallet/wallet_screens.dart` (`AssetDetailsScreen`) | done |
| `send/*` | `send/send_screens.dart` (form, confirm sheet, PIN, result; payment requests) | done (widget test, DEMO) |
| `receive/*` | `send/send_screens.dart` (`ReceiveScreen`, QR, payment link) | done |
| `scan` | `send/send_screens.dart` (`ScanScreen`, mobile_scanner + paste) | done (not tested on a camera) |
| `swap` | `trade/trade_screens.dart` | DEMO simulated / N/C elsewhere (widget test) |
| `buy`, `sell` | `trade/trade_screens.dart` | DEMO simulated / N/C elsewhere |
| `notifications` | `settings/settings_screens.dart` (`NotificationsScreen`: device + account) | done |
| `contacts/*` | — | **not migrated** |
| `(tabs)/settings` | `settings/settings_screens.dart` | done |
| `security` | `settings/settings_screens.dart` (`SecurityScreen`) | done |
| `settings/mode` | `settings/settings_screens.dart` (`ModeScreen`) | done |
| `settings/pin` | `settings/settings_screens.dart` (`ChangePinScreen`) | done |
| `settings/seed` | `settings/settings_screens.dart` (`ShowPhraseScreen`) | done |
| currency, language | `settings/settings_screens.dart` | done |
| theme (light / system) | — | **not migrated**: the Flutter app is dark only |
| delete wallet | `auth/auth_screens.dart` (`DeleteWalletScreen`) | done |

All screens render without layout errors in English, Russian and Arabic (RTL) in
`test/screens_tour_test.dart`, except the camera scanner (no camera in tests).

## Demo functionality

| Legacy feature | New location | Status |
|---|---|---|
| Demo ledger (balances, transfers, fees) | `M: core/demo/demo_ledger.dart` | done (tests) |
| Demo buy / sell / swap | `M: features/trade/`, `core/market/market.dart`; `B: modules/exchange` (DEMO quotes) | done (tests) |
| Synthetic prices only in DEMO, labelled | `M: state/wallet_state.dart` (`pricesProvider`), `B: integrations/market_data.py` | done |
| Two-phone demo page | Legacy Expo app (`public/demo.html`) | kept, linked from `W: /demo` |

## Integrations

| Legacy interface (`src/integrations/types.ts`) | New | Status |
|---|---|---|
| On-ramp, off-ramp, Apple Pay / Google Pay | `B: GET /v1/system/integrations`; mobile `NotConfiguredView` | N/C (DEMO simulated) |
| Swap | `B: modules/exchange` | N/C (DEMO simulated) |
| Exchange rates | `B: modules/market_data` (CoinGecko, server key optional) | done |
| Merchant QR payments | `B: modules/payment_requests`, `modules/merchants`; `W: /pay`; mobile scanner and send | done (server verifies on-chain) |
| Bank payments | — | N/C |
| Push | `B: modules/notifications` (token endpoint; delivery not connected) | partial; the app does not register for push |

## Web

| Legacy route | New | Status |
|---|---|---|
| `/` → `/demo.html` | `W: app/page.tsx` landing; demo via `/demo` | done |
| `/demo.html` (two phones) | Unchanged in the legacy app | kept |
| `/?single=1` (web wallet with the phrase in `localStorage`) | Replaced by the `W: /app/*` dashboard (no phrase in the browser). The legacy web wallet still runs for testing | kept (deprecated) |
| — new: account, watch-only portfolio, payment requests, merchant console, notifications, sessions | `W: app/app/*` | done |
| — new: public payment page | `W: app/pay/page.tsx` | done |

## Settings stored on the device

| Legacy store | New | Status |
|---|---|---|
| `settings.v1` (language, currency, auto-lock, hide balances) | `M: state/core_providers.dart` (`monvex.settings.v1`) | done (theme not migrated) |
| `contacts.v1` | — | not migrated |
| in-app notifications | `M: state/activity_state.dart` (outbox) + server notifications when signed in | done |
| `securityLog` | `M: state/activity_state.dart` (`monvex.securityLog.v1`) | done |

Legacy settings, demo balances and contacts are not imported into the Flutter app: it is a new
install with its own storage keys. Only the wallet carries over, through the recovery phrase.
