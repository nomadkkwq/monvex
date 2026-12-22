# Threat model

What MONVEX protects, from whom, and where the protection ends. Findings and their status are in [SECURITY_AUDIT.md](SECURITY_AUDIT.md); the mechanisms are described in [SECURITY.md](SECURITY.md).

## What is worth stealing

| Asset | Where it lives | If lost |
|---|---|---|
| Recovery phrase and private keys | Only on the phone, encrypted with a key made from the PIN | All funds, permanently |
| PIN | Nowhere. Only its effect on the encryption key | With the unlocked phone: all funds |
| Account session (access and refresh tokens) | Phone secure storage; browser tab for the web dashboard | Payment requests, history and addresses become visible. **No funds**: the API cannot sign |
| Payment requests and receiving addresses | API database | A changed address would redirect a payer's money |
| Merchant API keys | Merchant's server; only a hash in our database | Fake payment requests in the merchant's name |
| Provider keys, JWT secret, database password | Server environment | Forged sessions, quota abuse |

## Trust boundaries

1. **Phone and everything else.** The phrase never crosses this line. Signing happens before it.
2. **Phone and blockchain nodes.** Nodes are not trusted: chain ID, transaction contents, recipient and amount are checked on the phone.
3. **Clients and the API.** The API trusts no client claim about a payment. It reads the chain itself.
4. **API and providers.** A provider outage means "unknown", never "failed" or "zero balance".
5. **Browser and the API.** The web dashboard is watch-only. A full compromise of the web app exposes account data, not keys.

## Who might attack, and what stops them

| Attacker | Attempt | Defence | What remains |
|---|---|---|---|
| Thief with a locked phone | Reads storage, guesses the PIN | Encrypted phrase, platform secure storage, growing lock times, attempts counted before checking | A 6-digit PIN is weak against someone who extracts the storage of a rooted phone. Real protection there comes from the platform keystore |
| Someone who picks up an unlocked phone | Opens the wallet, sends money | Auto-lock when idle and in the background; PIN or biometrics for each send and for viewing the phrase | The time until the auto-lock |
| Malware on the phone | Swaps the copied address, takes screenshots | Full address on the confirmation screen, look-alike address warning, screenshots blocked on phrase screens (Android) | A rooted phone or malicious accessibility service can defeat any wallet app |
| Address-poisoning spammer | Sends dust from a similar address | Dust is hidden, look-alike warning needs an explicit tick | The user can still tick it |
| Malicious or broken node | Wrong chain, altered transaction, false status | Local checks before signing; server verifies with its own nodes and waits for confirmations | A node can hide information or delay a transaction |
| Password guesser | Tries leaked passwords | Limits per IP address and per account, Argon2id, sign-in history | No second factor for the account |
| Token thief | Reuses an old refresh token | Rotation; reuse ends the session | A stolen access token works until it expires (15 minutes). A refresh token repeated within 10 seconds is answered, and the theft shows at the owner's next refresh |
| Dishonest payer | Reuses one payment for two requests, submits someone else's transaction | One transaction settles one request; it must be newer than the request and match asset, address and amount | — |
| Injected script on the website | Steals the session | Policy that allows only our own scripts by hash; no third-party scripts | The refresh token is in the tab's `sessionStorage`, so a script that does get in can read it |
| Leaked server secrets | Forges sessions | Secrets only in the environment, start-up check for weak values | Needs a secret manager and rotation in production |

## Deliberately out of scope

- **Custodial storage.** MONVEX never holds user keys. If it ever should, that needs HSM or MPC signing, separation of duties, licensing and its own threat model, agreed separately. Nothing of this kind exists in the code.
- **Connecting to dApps.** The app signs only coin transfers and TRC-20 `transfer`. It cannot sign token approvals, so an "unlimited approval" cannot happen through MONVEX.
- **Rooted or jailbroken phones.**
