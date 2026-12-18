# MONVEX — контракт API (v1, проект)

Базовый адрес: `EXPO_PUBLIC_API_URL` + `/v1`. Пока переменная пуста, приложение не обращается к backend, а функции, которым он нужен, показывают `NOT_CONFIGURED`. Типы клиента — `src/integrations/types.ts`.

## Общие правила

- JSON, UTF-8. Суммы — **строки** десятичных чисел (`"25.50"`, `"0.000123"`), чтобы не терять точность.
- Время — миллисекунды Unix (`number`) в ответах, ISO 8601 в фильтрах.
- Заголовки: `Authorization: Bearer <access>`, `X-Request-Id` (UUID, клиент генерирует), `X-App-Version`, `X-App-Mode` (`TESTNET` | `PRODUCTION`; запросы из `DEMO` не отправляются).
- Изменяющие запросы: обязательный `Idempotency-Key` (UUID v4).
- Сервер **никогда** не принимает поля `mnemonic`, `seed`, `privateKey`, `pin`. Запрос с такими полями отклоняется `400 FORBIDDEN_FIELD` и пишется в аудит.

### Ошибки

```json
{ "error": { "code": "QUOTE_EXPIRED", "message": "Quote expired", "retryable": false, "requestId": "…" } }
```

| HTTP | `code` | Клиент (`IntegrationErrorCode`) |
|---|---|---|
| 400 | `VALIDATION`, `FORBIDDEN_FIELD` | `PROVIDER_ERROR` |
| 401 | `UNAUTHORIZED`, `TOKEN_EXPIRED` | обновить токен, затем повторить |
| 403 | `KYC_REQUIRED`, `REGION_BLOCKED` | `KYC_REQUIRED` / `DECLINED` |
| 404 | `NOT_FOUND` | `PROVIDER_ERROR` |
| 409 | `IDEMPOTENCY_MISMATCH`, `QUOTE_EXPIRED` | `QUOTE_EXPIRED` |
| 422 | `LIMIT_EXCEEDED`, `INSUFFICIENT_FUNDS` | то же |
| 429 | `RATE_LIMIT` | повторить после `Retry-After` |
| 502/503 | `PROVIDER_UNAVAILABLE`, `NOT_CONFIGURED` | `NETWORK` / `NOT_CONFIGURED` |
| 504 | `TIMEOUT` | `TIMEOUT` |

## Аутентификация

| Метод | Путь | Тело → ответ |
|---|---|---|
| POST | `/auth/otp` | `{ channel: "email" \| "sms", target }` → `{ challengeId, expiresAt }` |
| POST | `/auth/otp/verify` | `{ challengeId, code, device: { platform, appVersion } }` → `{ accessToken, refreshToken, expiresAt, user }` |
| POST | `/auth/refresh` | `{ refreshToken }` → новая пара токенов (старый refresh отзывается) |
| POST | `/auth/logout` | — → `204` |
| GET | `/devices` | → `[{ id, platform, lastSeenAt, current }]` |
| DELETE | `/devices/{id}` | → `204` |

## Профиль и адреса

| Метод | Путь | Описание |
|---|---|---|
| GET/PATCH | `/me` | `{ id, email, phone, locale, fiat, kycLevel }` |
| DELETE | `/me` | Удаление аккаунта (данные кошелька на устройстве не затрагиваются) |
| POST | `/wallets/challenge` | `{ chain, network, address }` → `{ message, nonce, expiresAt }` |
| POST | `/wallets` | `{ chain, network, address, nonce, signature }` → адрес подтверждён подписью **на устройстве** |
| GET | `/wallets` | Список подтверждённых адресов |

## Курсы и комиссии

| Метод | Путь | Ответ |
|---|---|---|
| GET | `/fx/rates?base=USD&quotes=AED,CNY,EUR,KZT` | `{ base, rates: { AED: "3.6725" }, source, asOf }` |
| GET | `/prices?assets=eth,trx,usdt,btc&fiat=USD` | `{ prices: { eth: { price: "…", change24h: "-1.2" } }, source, asOf }` |
| GET | `/fees/network?asset=usdt&network=tron-nile&to=T…` | `{ fee: "1.1", feeAsset: "trx", basis: "energy", asOf }` — оценка, финальную считает устройство |
| GET | `/fees/tariff` | `{ version, rules }` |

## Покупка и продажа (через лицензированного партнёра)

| Метод | Путь | Описание |
|---|---|---|
| GET | `/ramp/methods?direction=buy&fiat=AED&country=AE` | `[{ method: "apple_pay" \| "google_pay" \| "card" \| "bank_transfer", min, max }]` |
| POST | `/ramp/quotes` | `{ direction, asset, network, fiat, fiatAmount? , cryptoAmount?, walletAddress }` → `RampQuote` |
| POST | `/ramp/orders` | `{ quoteId, method, payoutMethodId? }` + `Idempotency-Key` → `RampOrder` (для buy — `checkoutUrl` партнёра; Apple/Google Pay открываются на стороне партнёра) |
| GET | `/ramp/orders/{id}` | `RampOrder` |
| GET | `/ramp/orders?status=&cursor=` | Список с курсором |

`RampOrder.status`: `created`, `pending_payment`, `processing`, `completed`, `failed`, `refunded`, `expired`. Для продажи ответ содержит `depositAddress` и сумму: криптовалюту отправляет само приложение обычной подписанной транзакцией.

## Обмен

| Метод | Путь | Описание |
|---|---|---|
| POST | `/swap/quotes` | `{ from, to, give, walletAddress }` → `{ id, give, receive, fee, route, expiresAt }` |
| POST | `/swap/execute` | `{ quoteId }` + `Idempotency-Key` → `{ id, status, unsignedTx? }` — если нужна подпись, приложение проверяет `unsignedTx` (как сейчас для TRON) и подписывает локально |
| GET | `/swap/{id}` | Статус |

## Платёжные запросы и QR продавцов

| Метод | Путь | Описание |
|---|---|---|
| POST | `/payment-requests` | `{ asset, network, address, amount, memo?, expiresIn }` + `Idempotency-Key` → `{ id, link: "monvex:pay?…", qr, expiresAt }` |
| GET | `/payment-requests/{id}` | `{ status: "open" \| "paid" \| "expired", paidTxHash? }` |
| POST | `/merchant/resolve` | `{ payload }` → `MerchantInvoice` (`merchantName`, сумма, адрес оплаты, срок) |
| POST | `/merchant/invoices/{id}/payment` | `{ txHash }` + `Idempotency-Key` → `{ status }` — сервер сверяет транзакцию в блокчейне |

## История

| Метод | Путь | Описание |
|---|---|---|
| GET | `/history?address=&chain=&cursor=&limit=50` | Объединённая лента: транзакции сети + заявки, `{ items: [{ type, asset, network, amount, fee, status, confirmations, hash, explorerUrl, orderId?, timestamp }], nextCursor }` |

## Уведомления

| Метод | Путь | Описание |
|---|---|---|
| POST | `/push/subscriptions` | `{ token, platform }` → `{ subscriptionId }` |
| DELETE | `/push/subscriptions/{id}` | → `204` |
| GET/PATCH | `/notifications/settings` | `{ incoming: true, orders: true, security: true }` |

## Вебхуки провайдеров (входящие)

`POST /webhooks/{provider}` — подпись в заголовке провайдера. Ответ `200 { received: true }` сразу после записи события. Повторная доставка того же `event_id` — `200` без повторной обработки.

## Соответствие клиентским интерфейсам

| Интерфейс в `src/integrations/types.ts` | Эндпоинты |
|---|---|
| `OnRampProvider` | `/ramp/methods`, `/ramp/quotes`, `/ramp/orders` (`direction=buy`) |
| `OffRampProvider` | то же (`direction=sell`) |
| `WalletPayProvider` | `/ramp/methods` (наличие `apple_pay`/`google_pay`) |
| `SwapProvider` | `/swap/*` |
| `FxRatesProvider` | `/fx/rates` |
| `MerchantQrProvider` | `/merchant/*` |
| `BankPaymentProvider` | `/ramp/methods?method=bank_transfer`, выплаты партнёра |
| `PushProvider` | `/push/subscriptions` |
