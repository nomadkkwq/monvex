# Integrations

What is connected today, and how to connect the rest. `GET /v1/system/integrations?mode=TESTNET` (or `DEMO`) reports the same statuses.

| Integration | DEMO | TESTNET | What a real connection needs |
|---|---|---|---|
| Ethereum Sepolia, TRON Nile, Bitcoin Testnet4 | Simulated on the phone | **Real**, read by the server | Contracted nodes for mainnet |
| Prices (CoinGecko) | Live, or synthetic and marked so | **Real** | A paid key for guaranteed limits |
| Buying and selling crypto | Simulated | Not configured | Licensed partner, KYC, legal review |
| Cards, Apple Pay, Google Pay | Simulated | Not configured | Payment partner; Apple and Google merchant accounts |
| Bank transfers | Not available | Not configured | Bank or payment institution |
| Swap | Simulated | Not configured | DEX aggregator or exchange partner |
| Identity check (KYC) | Not available | Not configured | KYC partner, data processing agreement |
| Push messages | Not available | Tokens are stored, nothing is sent | Apple Push and Firebase keys |

"Not configured" means that the screen or the API says so. No invented answer takes its place.

## Connecting a partner

The interfaces are in [`apps/backend/app/integrations/providers.py`](../apps/backend/app/integrations/providers.py). Nothing implements them yet.

1. Write one adapter class for the interface in `app/integrations/`. The chain clients in `integrations/blockchain/` show the style: own timeouts, and every odd answer becomes `ProviderUnavailable`.
2. Add its keys to `Settings` as `SecretStr` with an empty default and to `.env.example` without a value. The integration stays "not configured" while a key is missing.
3. Store orders in a new table, created by an Alembic migration, with the partner's order id unique, so that a repeated webhook changes nothing.
4. Add the webhook route. It needs the raw body, a signature check in constant time, and a limit on the age of the message. It must not require a user session.
5. Report `READY` in `integrations/registry.py` only when the keys are set and the mode allows the partner's environment (sandbox keys in TESTNET only).
6. Test with a fake transport: success, refusal, timeout, a repeated webhook, a wrong signature, and two parallel requests with one idempotency key.
7. Replace the "not available" screens in the app and on the website.

## Rules that do not change

- Recovery phrases, private keys and PINs stay on the phone. A swap or a sale is signed there, after the app has checked the transaction against the quote.
- Card data never reaches the MONVEX server. It would bring the server into the scope of PCI DSS.
- The partner sends bought coins straight to the user's address. MONVEX holds no user funds.
- A payment counts as done after the partner's signed message or a request to the partner, never because a phone said so.
