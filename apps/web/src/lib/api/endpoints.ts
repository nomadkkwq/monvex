import type { ApiClient } from "./client";
import { newIdempotencyKey } from "./client";
import type {
  AddressBalances,
  ApiKey,
  ApiKeyCreated,
  Asset,
  Chart,
  ChartRange,
  EnvironmentInfo,
  Integration,
  Merchant,
  Network,
  Notification,
  NotificationPreferences,
  Page,
  PaymentRequest,
  PaymentRequestCreate,
  Prices,
  PublicPaymentRequest,
  SessionInfo,
  TokenPair,
  Transaction,
  User,
  Wallet,
} from "./types";

/** Every path used by the web app. tests/contract.test.ts checks each one against docs/api/openapi.json. */
export const PATHS = {
  environment: "/system/environment",
  integrations: "/system/integrations",
  register: "/auth/register",
  login: "/auth/login",
  logout: "/auth/logout",
  sessions: "/auth/sessions",
  session: "/auth/sessions/{session_id}",
  me: "/me",
  password: "/me/password",
  wallets: "/wallets",
  walletAddresses: "/wallets/{wallet_id}/addresses",
  networks: "/networks",
  assets: "/assets",
  balances: "/blockchain/balances",
  prices: "/market/prices",
  chart: "/market/charts/{coingecko_id}",
  transactions: "/transactions",
  transaction: "/transactions/{transaction_id}",
  transactionVerify: "/transactions/{transaction_id}/verify",
  paymentRequests: "/payment-requests",
  paymentRequestCancel: "/payment-requests/{request_id}/cancel",
  paymentRequestVerify: "/payment-requests/{request_id}/verify",
  publicPaymentRequest: "/public/payment-requests/{public_id}",
  publicPayment: "/public/payment-requests/{public_id}/payments",
  merchants: "/merchants",
  merchant: "/merchants/me",
  apiKeys: "/merchants/me/api-keys",
  apiKey: "/merchants/me/api-keys/{key_id}",
  notifications: "/notifications",
  unread: "/notifications/unread-count",
  notificationRead: "/notifications/{notification_id}/read",
  notificationsReadAll: "/notifications/read-all",
  notificationPrefs: "/notifications/preferences",
} as const;

function fill(path: string, params: Record<string, string>): string {
  return path.replace(/\{(\w+)\}/g, (_, key: string) => encodeURIComponent(params[key] ?? ""));
}

const WEB_DEVICE = { platform: "web" as const, name: "Web dashboard" };

export function endpoints(api: ApiClient) {
  const r = api.request;
  return {
    environment: () => r<EnvironmentInfo>(PATHS.environment, { auth: false }),
    integrations: () => r<Integration[]>(PATHS.integrations, { auth: false }),

    register: (email: string, password: string, displayName?: string) =>
      r<TokenPair>(PATHS.register, {
        method: "POST",
        auth: false,
        body: { email, password, display_name: displayName || null, device: WEB_DEVICE },
      }),
    login: (email: string, password: string) =>
      r<TokenPair>(PATHS.login, { method: "POST", auth: false, body: { email, password, device: WEB_DEVICE } }),
    logout: () => r<void>(PATHS.logout, { method: "POST" }),
    sessions: () => r<SessionInfo[]>(PATHS.sessions),
    revokeSession: (id: string) => r<void>(fill(PATHS.session, { session_id: id }), { method: "DELETE" }),

    me: () => r<User>(PATHS.me),
    updateMe: (patch: Partial<Pick<User, "display_name" | "locale" | "fiat_currency">>) =>
      r<User>(PATHS.me, { method: "PATCH", body: patch }),
    changePassword: (current: string, next: string) =>
      r<void>(PATHS.password, { method: "POST", body: { current_password: current, new_password: next } }),
    deleteAccount: (password: string) =>
      r<void>(PATHS.me, { method: "DELETE", body: { password, confirm: "DELETE" } }),

    wallets: () => r<Wallet[]>(PATHS.wallets),
    createWallet: (label: string, addresses: { network_id: string; address: string }[]) =>
      r<Wallet>(PATHS.wallets, { method: "POST", body: { label, addresses } }),
    addAddress: (walletId: string, entry: { network_id: string; address: string }) =>
      r<Wallet>(fill(PATHS.walletAddresses, { wallet_id: walletId }), { method: "POST", body: entry }),
    networks: () => r<Network[]>(PATHS.networks, { auth: false }),
    assets: () => r<Asset[]>(PATHS.assets, { auth: false }),
    balances: (networkId: string, address: string) =>
      r<AddressBalances>(PATHS.balances, { query: { network_id: networkId, address } }),
    prices: () => r<Prices>(PATHS.prices, { auth: false }),
    chart: (coin: string, fiat: string, range: ChartRange) =>
      r<Chart>(fill(PATHS.chart, { coingecko_id: coin }), { auth: false, query: { fiat: fiat.toLowerCase(), range } }),

    transactions: (cursor?: string | null, status?: string) =>
      r<Page<Transaction>>(PATHS.transactions, { query: { cursor, limit: 25, status } }),
    transaction: (id: string) => r<Transaction>(fill(PATHS.transaction, { transaction_id: id })),
    verifyTransaction: (id: string) =>
      r<Transaction>(fill(PATHS.transactionVerify, { transaction_id: id }), { method: "POST" }),

    paymentRequests: (cursor?: string | null) =>
      r<Page<PaymentRequest>>(PATHS.paymentRequests, { query: { cursor, limit: 25 } }),
    createPaymentRequest: (body: PaymentRequestCreate, idempotencyKey = newIdempotencyKey()) =>
      r<PaymentRequest>(PATHS.paymentRequests, { method: "POST", body, idempotencyKey }),
    cancelPaymentRequest: (id: string) =>
      r<void>(fill(PATHS.paymentRequestCancel, { request_id: id }), { method: "POST" }),
    verifyPaymentRequest: (id: string) =>
      r<PaymentRequest>(fill(PATHS.paymentRequestVerify, { request_id: id }), { method: "POST" }),
    publicPaymentRequest: (publicId: string) =>
      r<PublicPaymentRequest>(fill(PATHS.publicPaymentRequest, { public_id: publicId }), { auth: false }),
    submitPayment: (publicId: string, txHash: string) =>
      r<PublicPaymentRequest>(fill(PATHS.publicPayment, { public_id: publicId }), {
        method: "POST",
        auth: false,
        body: { tx_hash: txHash },
      }),

    merchant: () => r<Merchant>(PATHS.merchant),
    createMerchant: (body: { name: string; website?: string | null; support_email?: string | null }) =>
      r<Merchant>(PATHS.merchants, { method: "POST", body }),
    updateMerchant: (body: { name: string; website?: string | null; support_email?: string | null }) =>
      r<Merchant>(PATHS.merchant, { method: "PUT", body }),
    apiKeys: () => r<ApiKey[]>(PATHS.apiKeys),
    createApiKey: (label: string) => r<ApiKeyCreated>(PATHS.apiKeys, { method: "POST", body: { label } }),
    revokeApiKey: (id: string) => r<void>(fill(PATHS.apiKey, { key_id: id }), { method: "DELETE" }),

    notifications: (cursor?: string | null) =>
      r<Page<Notification>>(PATHS.notifications, { query: { cursor, limit: 30 } }),
    unreadCount: () => r<{ unread: number }>(PATHS.unread),
    markRead: (id: string) => r<void>(fill(PATHS.notificationRead, { notification_id: id }), { method: "POST" }),
    markAllRead: () => r<void>(PATHS.notificationsReadAll, { method: "POST" }),
    notificationPrefs: () => r<NotificationPreferences>(PATHS.notificationPrefs),
    setNotificationPrefs: (prefs: NotificationPreferences) =>
      r<NotificationPreferences>(PATHS.notificationPrefs, { method: "PUT", body: prefs }),
  };
}

export type Endpoints = ReturnType<typeof endpoints>;
