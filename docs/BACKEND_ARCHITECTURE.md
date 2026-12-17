# MONVEX — архитектура backend

Статус: проект. Backend не реализован. Документ задаёт границы и устройство сервиса, чтобы подключать партнёров без переделки приложения.

```
Mobile App ──HTTPS──► Backend API (NestJS) ──► PostgreSQL
                          │                      ▲
                          ├──► Redis (очереди, лимиты, кэш курсов)
                          ├──► External Providers (on/off-ramp, KYC, swap, FX, push)
                          └──► Blockchain indexers / RPC (только чтение)
Providers ──webhooks──► Backend API
```

## 1. Граница: что на устройстве, что на сервере

MONVEX — некастодиальный кошелёк. Сервер **никогда** не получает фразу, приватные ключи, PIN, его хэш или биометрию и не подписывает транзакции.

| Данные | Устройство | Сервер |
|---|---|---|
| Сид-фраза, приватные ключи, PIN | ✅ только здесь | ❌ никогда |
| Подпись транзакций | ✅ | ❌ |
| Публичные адреса | ✅ | ✅ привязка к аккаунту для истории, уведомлений и заявок (с согласия пользователя) |
| Профиль, email/телефон, язык, валюта | кэш | ✅ |
| Статус KYC | флаг | ✅ ссылка на запись у KYC-провайдера; документы хранит провайдер |
| Заявки на покупку/продажу/обмен | отображение | ✅ источник истины |
| История операций в блокчейне | кэш | ✅ индексированная копия (публичные данные) |
| Платёжные запросы и счета продавцов | QR и ссылка | ✅ |
| Курсы, котировки, комиссии | отображение | ✅ |
| Токены push | — | ✅ |
| Журнал аудита | локальный журнал безопасности | ✅ серверный журнал действий |

Обычный backend не должен хранить фразы некастодиальных кошельков даже в зашифрованном виде. Облачная резервная копия, если она понадобится, — отдельный продукт с шифрованием на устройстве и отдельным аудитом.

## 2. Модули NestJS

| Модуль | Ответственность |
|---|---|
| `auth` | Вход по email/телефону с одноразовым кодом, подтверждение владения адресом подписью сообщения (SIWE-подобно, EIP-4361 для ETH), JWT доступа 15 мин + ротация refresh-токенов, список устройств |
| `users` | Профиль, настройки, согласия, удаление аккаунта |
| `wallets` | Публичные адреса пользователя по сетям, подтверждение владения подписью |
| `kyc` | Сессии у KYC-провайдера, статусы, вебхуки |
| `quotes` | Котировки покупки/продажи/обмена у провайдеров, срок жизни, фиксация |
| `orders` | Заявки on-ramp, off-ramp, swap; машина состояний; сверка с вебхуками |
| `payment-requests` | Запросы на оплату и счета продавцов, QR-нагрузка, статус оплаты по блокчейну |
| `history` | Индексированная история по адресам, объединение с заявками |
| `fx` | Курсы фиатных валют и криптовалют, кэш, источник и время |
| `fees` | Комиссии сетей (оценка), комиссии провайдеров, комиссия MONVEX — с версией тарифа |
| `notifications` | Push (APNs, FCM), шаблоны, настройки, дедупликация |
| `webhooks` | Приём вебхуков провайдеров: проверка подписи, идемпотентность, очередь |
| `audit` | Неизменяемый журнал действий пользователей и операторов |
| `admin` | Внутренние операции с разграничением прав, всё через `audit` |

## 3. Модель данных PostgreSQL (основные таблицы)

```
users(id uuid pk, email citext unique, phone text unique, locale, fiat, status, created_at, deleted_at)
devices(id uuid pk, user_id fk, platform, app_version, push_token_enc, last_seen_at, revoked_at)
sessions(id uuid pk, user_id fk, device_id fk, refresh_hash, expires_at, revoked_at)
wallet_addresses(id uuid pk, user_id fk, chain, network, address, verified_at, unique(chain, network, address))
kyc_profiles(user_id pk fk, provider, provider_ref, level, status, updated_at)
quotes(id uuid pk, user_id fk, kind, provider, asset, network, fiat, fiat_amount numeric(20,2), crypto_amount numeric(38,18),
       rate numeric(38,18), fee_provider numeric, fee_network numeric, fee_app numeric, tariff_version, expires_at, created_at)
orders(id uuid pk, user_id fk, quote_id fk, kind, provider, provider_ref, status, wallet_address, tx_hash,
       failure_code, idempotency_key, created_at, updated_at, unique(user_id, idempotency_key))
order_events(id bigserial pk, order_id fk, from_status, to_status, source, payload_hash, created_at)
payment_requests(id uuid pk, user_id fk, merchant_id fk null, asset, network, address, amount numeric, memo, status,
       expires_at, paid_tx_hash, created_at)
chain_txs(chain, network, hash, address, direction, asset, amount numeric(38,18), fee numeric, status, block, seen_at,
       primary key(chain, network, hash, address, direction))
fx_rates(base, quote, rate numeric(38,18), source, as_of, primary key(base, quote, source, as_of))
fee_tariffs(version pk, rules jsonb, active_from, active_to)
notifications(id uuid pk, user_id fk, kind, payload jsonb, dedupe_key unique, sent_at, read_at)
webhook_events(id uuid pk, provider, event_id, signature_ok bool, payload jsonb, received_at, processed_at, error,
       unique(provider, event_id))
idempotency_keys(key, user_id, route, request_hash, response jsonb, status, created_at, primary key(user_id, key))
audit_log(id bigserial pk, actor_type, actor_id, action, target_type, target_id, ip inet, user_agent, details jsonb, created_at)
```

Деньги — `numeric`, не `float`. Криптосуммы — до 18 знаков, фиат — 2. Все времена — `timestamptz`.

## 4. Машина состояний заявки

```
created → pending_payment → processing → completed
   │            │               │
   └────────────┴───────────────┴──► failed / expired / refunded
```
Переходы только вперёд, каждый пишется в `order_events`. Источник перехода — вебхук провайдера, опрос провайдера по расписанию или блокчейн-индексатор. Расхождения ставят заявку в очередь ручной проверки, а не «угадывают» статус.

## 5. Идемпотентность

- Все изменяющие запросы (`POST /orders`, `POST /payment-requests`, `POST /swap/execute`) требуют заголовок `Idempotency-Key` (UUID v4).
- Ключ хранится 24 часа вместе с хэшем тела. Повтор с тем же телом возвращает сохранённый ответ; с другим телом — `409 IDEMPOTENCY_MISMATCH`.
- Вебхуки дедуплицируются по `(provider, event_id)`.
- К провайдерам отправляем свой ключ идемпотентности, производный от `order.id`.

## 6. Вебхуки провайдеров

1. Проверка подписи (HMAC или подпись провайдера) и времени; список разрешённых IP, если провайдер его даёт.
2. Запись в `webhook_events` до обработки, ответ `200` сразу.
3. Обработка в очереди (BullMQ/Redis) с повторами и экспоненциальной задержкой; после N неудач — в очередь ручной проверки.
4. Никогда не доверяем сумме из вебхука без сверки с заявкой и, где возможно, с блокчейном.

## 7. Безопасность сервиса

- TLS 1.2+, HSTS; mTLS или подписанные запросы к провайдерам, если поддерживается.
- Секреты в менеджере секретов (не в репозитории и не в переменных образа).
- Ограничение частоты по пользователю, устройству и IP; отдельные лимиты на вход и котировки.
- Валидация входа (class-validator), строгие DTO, запрет лишних полей.
- Шифрование чувствительных полей (push-токены, контакты) на уровне приложения.
- Принцип наименьших прав для БД; отдельные роли для чтения аналитики.
- Журнал аудита без персональных данных в открытом виде.

## 8. Мониторинг и эксплуатация

- Метрики (Prometheus/OpenTelemetry): задержки API, ошибки по провайдерам, доля неуспешных заявок, возраст необработанных вебхуков, отставание индексатора.
- Трассировка запросов с `request_id`, который возвращается клиенту.
- Оповещения: провайдер недоступен, заявки «зависли» дольше SLA, расхождение статусов.
- Логи без фраз, ключей, полных номеров карт и документов.
- Резервное копирование PostgreSQL с проверкой восстановления; миграции через Prisma/TypeORM migrations.
- Среды: `dev`, `staging` (тестовые сети и песочницы провайдеров), `production`. Мобильный режим TESTNET работает со `staging`.

## 9. Решения, которые принимает владелец продукта

- Юрисдикция и лицензирование (например, VARA/CBUAE в ОАЭ), выбор лицензированных партнёров для фиата, KYC и выплат.
- Нужен ли аккаунт для базовых функций кошелька (сейчас — нет).
- Хранение истории на сервере и срок хранения персональных данных.
- Тариф комиссии MONVEX.
