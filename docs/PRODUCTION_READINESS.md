# Production readiness

**MONVEX is not ready for real money.** It works as a demo and on test networks. This page lists what is missing, who has to provide it, and how to tell that it is done.

## The three environments

| | DEMO | TESTNET (default) | PRODUCTION |
|---|---|---|---|
| Balances and transfers | Simulated on the phone | Real, on Sepolia, Nile and Testnet4. The coins are worth nothing | Off |
| Buy, sell, swap | Simulated | "Not available" screen | Off |
| Prices | Live or synthetic; synthetic ones are marked | Live (CoinGecko) | — |
| Label on screen | "Demo" on every screen | "Testnet" on every screen | — |

What keeps them apart:

- **App:** `productionReady = false` in `apps/mobile/lib/config/app_mode.dart`. PRODUCTION cannot be chosen, and no mainnet network, node or token is configured in the app or the API, so none can be used by mistake.
- **API:** refuses PRODUCTION until four switches confirm mainnet setup, partners, a security audit and legal approval (`MONVEX_PRODUCTION_*`).
- **Records:** each one stores its mode, and database rules stop a demo record from becoming a paid one.

So a release build made today is a testnet build. That is intended: turning PRODUCTION on takes code changes, not only a setting.

## What must be provided from outside

| Needed | Why | Who |
|---|---|---|
| Android phone, iPhone, Android SDK, a Mac with Xcode | Biometrics, secure storage, camera, screenshots and smoothness have never been checked on a device | Owner |
| App identifiers, developer accounts, signing keys | `com.monvex.monvex` is a placeholder. The Android release build is signed with the debug key | Owner |
| Contracts with node providers for each mainnet | The public test nodes give no guarantees | Owner |
| Licensed partners: buying and selling, swaps, cards, Apple Pay, Google Pay, bank transfers | Needs contracts, keys and often a licence. Until then the screens say "not available" | Owner and lawyers |
| Legal review: licences, sanctions, tax, privacy, terms of use | Depends on the countries of launch | Lawyers |
| Independent security audit and penetration test | Our own review does not replace them | External company |
| Server, domain, TLS certificate, PostgreSQL with backups, Redis | Nothing is deployed | Owner |
| Secret manager | Secrets are environment variables now | Owner |
| Mail and push providers | E-mail confirmation, password recovery and push do not work without them | Owner |

## What still has to be built

| Item | Next step |
|---|---|
| Check biometrics on devices | Turn it on, add a new finger, and make sure the app asks for the PIN. Try Android 9 and later, and Face ID |
| Mainnet networks and tokens | Add them with their own checks and tests. The derivation paths of existing wallets must not change |
| Sending Bitcoin | Choosing inputs, fees, signing, tests against known vectors |
| Lock time that survives an app restart | Use the time since the phone started. Needs a small native plugin |
| Signing off the UI thread | Key derivation already runs in the background; signing does not yet |
| Website sessions in `HttpOnly` cookies | A small server part for the website, with CSRF protection |
| Second factor, e-mail confirmation, password recovery | After a mail provider is chosen |
| Certificate pinning, root and jailbreak detection | Decide together with the auditor |
| Chinese and Arabic for the newest texts | They appear in English now |

## Operations before launch

- Monitoring: API errors and response times, node failures, unusual numbers of failed sign-ins, stuck payments.
- An incident plan: who is called, how to switch payments off, how to replace secrets, how to tell users.
- Backups that have been restored at least once.
- An address for vulnerability reports.
- Turn on the transaction poller (`MONVEX_TX_POLLER_ENABLED`), in one separate process. It is off by default, and without it a payment is checked only when somebody opens it.
- PostgreSQL that asks for a password (`scram-sha-256`) and does not listen on every network interface.

## If MONVEX ever holds user funds

It does not, and no such code exists. Holding keys for users is a different product: it needs an HSM or MPC signing service, several people to approve a withdrawal, limits and delays, separate cold storage, daily reconciliation, insurance and a licence. The first step would be a written architecture and a separate decision by the owner. It must not be added to this code as a setting.

## Ready means

- [ ] Every scenario from `docs/MIGRATION_STATUS.md` done by hand on Android and iOS
- [ ] Independent audit finished and its high and medium findings closed
- [ ] Partner, node and legal contracts signed
- [ ] Release builds signed with real keys and accepted by the stores
- [ ] CI green, monitoring on, a backup restored
