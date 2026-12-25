// Hand-written mirror of the FastAPI schemas the web uses (docs/api/openapi.json is the source of truth;
// tests/contract.test.ts fails when an endpoint used here disappears from that document).

export type AppMode = "DEMO" | "TESTNET" | "PRODUCTION";
export type Fiat = "USD" | "EUR" | "AED" | "CNY" | "KZT";
export type Locale = "en" | "ru" | "zh" | "ar";

export interface ApiErrorBody {
  code: string;
  message: string;
  retryable: boolean;
  request_id?: string;
  details?: Record<string, unknown> | null;
}

export interface Page<T> {
  items: T[];
  next_cursor?: string | null;
}

export interface User {
  id: string;
  email: string;
  display_name: string | null;
  role: string;
  locale: Locale | string;
  fiat_currency: Fiat | string;
  created_at: string;
}

export interface TokenPair {
  token_type?: "bearer";
  access_token: string;
  access_token_expires_at: string;
  refresh_token: string;
  refresh_token_expires_at: string;
  session_id: string;
  user: User;
}

export interface SessionInfo {
  id: string;
  platform: string | null;
  device_name: string | null;
  created_at: string;
  last_used_at: string | null;
  expires_at: string;
  current: boolean;
}

export interface Network {
  id: string;
  chain: string;
  name: string;
  tier: string;
  evm_chain_id: number | null;
  required_confirmations: number;
  explorer_tx_url: string;
  explorer_address_url: string;
}

export interface Asset {
  id: string;
  network_id: string;
  symbol: string;
  name: string;
  decimals: number;
  kind: string;
  contract_address: string | null;
  coingecko_id: string | null;
  demo_only: boolean;
}

export interface WalletAddress {
  id: string;
  network_id: string;
  address: string;
  derivation_path: string | null;
  verified: boolean;
  verified_at: string | null;
}

export interface Wallet {
  id: string;
  label: string;
  created_at: string;
  addresses: WalletAddress[];
}

export interface Balance {
  asset_id: string;
  symbol: string;
  decimals: number;
  balance: string | null;
  balance_display: string | null;
  error?: string | null;
}

export interface AddressBalances {
  network_id: string;
  address: string;
  balances: Balance[];
}

export interface AssetPrice {
  coingecko_id: string;
  prices: Record<string, string>;
  change_24h_pct: string | null;
}

export interface Prices {
  source: string;
  synthetic: boolean;
  as_of: string;
  assets: AssetPrice[];
}

export type ChartRange = "1D" | "1W" | "1M" | "1Y";

export interface Chart {
  coingecko_id: string;
  fiat: string;
  range: ChartRange;
  source: string;
  synthetic: boolean;
  points: [number, string][];
}

export type TxStatus = "pending" | "confirmed" | "failed" | "dropped" | "simulated";

export interface TransactionEvent {
  from_status: string | null;
  to_status: string;
  source: string;
  details: Record<string, unknown> | null;
  created_at: string;
}

export interface Transaction {
  id: string;
  mode: AppMode;
  network_id: string;
  asset_id: string;
  symbol: string;
  decimals: number;
  direction: "out" | "in" | "self" | string;
  from_address: string;
  to_address: string;
  amount: string;
  amount_display: string;
  fee: string | null;
  fee_asset_id: string | null;
  tx_hash: string;
  status: TxStatus | string;
  status_reason: string | null;
  simulated: boolean;
  confirmations: number;
  required_confirmations: number;
  block_number: number | null;
  explorer_url: string | null;
  note: string | null;
  created_at: string;
  updated_at: string;
  confirmed_at: string | null;
  events?: TransactionEvent[] | null;
}

export type PaymentRequestStatus =
  | "open"
  | "pending_verification"
  | "paid"
  | "expired"
  | "cancelled"
  | "simulated_paid";

export interface PaymentRequest {
  id: string;
  public_id: string;
  mode: AppMode;
  network_id: string;
  asset_id: string;
  symbol: string;
  receive_address: string;
  amount: string;
  amount_display: string;
  memo: string | null;
  external_reference: string | null;
  status: PaymentRequestStatus | string;
  simulated: boolean;
  expires_at: string;
  paid_at: string | null;
  paid_tx_hash: string | null;
  pending_tx_hash: string | null;
  merchant_id: string | null;
  payment_link: string;
  created_at: string;
}

export interface PaymentRequestCreate {
  asset_id: string;
  receive_address: string;
  amount: string;
  memo?: string | null;
  external_reference?: string | null;
  expires_in_seconds?: number;
}

export interface PublicPaymentRequest {
  public_id: string;
  mode: AppMode;
  network_id: string;
  network_name: string;
  asset_id: string;
  symbol: string;
  decimals: number;
  receive_address: string;
  amount: string;
  amount_display: string;
  memo: string | null;
  merchant_name: string | null;
  status: PaymentRequestStatus | string;
  simulated: boolean;
  expires_at: string;
  paid_at: string | null;
  payment_link: string;
  explorer_url: string | null;
}

export interface Merchant {
  id: string;
  name: string;
  website: string | null;
  support_email: string | null;
  status: string;
  created_at: string;
}

export interface ApiKey {
  id: string;
  label: string;
  prefix: string;
  created_at: string;
  last_used_at: string | null;
  revoked_at: string | null;
}

export interface ApiKeyCreated extends ApiKey {
  secret: string;
}

export interface Notification {
  id: string;
  kind: string;
  title: string;
  body: string;
  data: Record<string, unknown> | null;
  mode: string | null;
  created_at: string;
  read_at: string | null;
}

export interface NotificationPreferences {
  transactions: boolean;
  payment_requests: boolean;
  security: boolean;
  product_updates: boolean;
}

export interface EnvironmentInfo {
  api_version: string;
  environment: string;
  available_modes: AppMode[];
  production_blockers: string[];
  custody?: string;
}

export interface Integration {
  id: string;
  name: string;
  status: string;
  requires_licensed_partner: boolean;
}
