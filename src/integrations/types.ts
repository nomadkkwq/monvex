import type { AssetId, Fiat } from '@/config';

export type IntegrationId = 'onRamp' | 'offRamp' | 'walletPay' | 'swap' | 'fxRates' | 'merchantQr' | 'bankPayments' | 'push';

export type IntegrationStatus = 'DEMO' | 'NOT_CONFIGURED' | 'READY';

export type IntegrationErrorCode =
  | 'NOT_CONFIGURED'
  | 'UNAVAILABLE_IN_MODE'
  | 'NETWORK'
  | 'TIMEOUT'
  | 'DECLINED'
  | 'CANCELLED'
  | 'QUOTE_EXPIRED'
  | 'LIMIT_EXCEEDED'
  | 'KYC_REQUIRED'
  | 'INSUFFICIENT_FUNDS'
  | 'PROVIDER_ERROR';

export type IntegrationError = { code: IntegrationErrorCode; retryable: boolean; detail?: string };

export type Outcome<T> = { ok: true; value: T } | { ok: false; error: IntegrationError };

export type OrderStatus = 'created' | 'pending_payment' | 'processing' | 'completed' | 'failed' | 'refunded' | 'expired';

export type Money = { amount: string; currency: Fiat };

export type RampQuoteRequest = { assetId: AssetId; fiat: Fiat; fiatAmount?: string; cryptoAmount?: string; walletAddress: string };

export type RampQuote = {
  id: string;
  assetId: AssetId;
  fiat: Money;
  cryptoAmount: string;
  rate: string;
  fees: { provider: Money; network: Money };
  expiresAt: number;
};

export type RampOrder = { id: string; status: OrderStatus; checkoutUrl?: string; txHash?: string; updatedAt: number };

export type WalletPayMethod = 'apple_pay' | 'google_pay' | 'card' | 'bank_transfer';

export interface OnRampProvider {
  readonly id: string;
  supportedMethods(): Promise<Outcome<WalletPayMethod[]>>;
  getQuote(req: RampQuoteRequest): Promise<Outcome<RampQuote>>;
  createOrder(quoteId: string, method: WalletPayMethod, idempotencyKey: string): Promise<Outcome<RampOrder>>;
  getOrder(orderId: string): Promise<Outcome<RampOrder>>;
}

export interface OffRampProvider {
  readonly id: string;
  getQuote(req: RampQuoteRequest): Promise<Outcome<RampQuote>>;
  createOrder(quoteId: string, payoutMethodId: string, idempotencyKey: string): Promise<Outcome<RampOrder & { depositAddress?: string }>>;
  getOrder(orderId: string): Promise<Outcome<RampOrder>>;
}

export interface WalletPayProvider {
  readonly id: string;
  isAvailable(method: 'apple_pay' | 'google_pay'): Promise<Outcome<boolean>>;
}

export type SwapQuoteResult = { id: string; from: AssetId; to: AssetId; give: string; receive: string; fee: string; expiresAt: number };

export interface SwapProvider {
  readonly id: string;
  getQuote(from: AssetId, to: AssetId, give: string, walletAddress: string): Promise<Outcome<SwapQuoteResult>>;
  execute(quoteId: string, idempotencyKey: string): Promise<Outcome<{ id: string; status: OrderStatus; txHash?: string }>>;
}

export interface FxRatesProvider {
  readonly id: string;
  getRates(base: Fiat, quotes: Fiat[]): Promise<Outcome<{ rates: Record<string, string>; asOf: number }>>;
}

export type MerchantInvoice = { id: string; merchantName: string; amount: Money; assetId: AssetId; payTo: string; expiresAt: number };

export interface MerchantQrProvider {
  readonly id: string;
  resolve(payload: string): Promise<Outcome<MerchantInvoice>>;
  reportPayment(invoiceId: string, txHash: string, idempotencyKey: string): Promise<Outcome<{ status: OrderStatus }>>;
}

export interface BankPaymentProvider {
  readonly id: string;
  listPayoutMethods(): Promise<Outcome<{ id: string; label: string }[]>>;
}

export interface PushProvider {
  readonly id: string;
  register(deviceToken: string, platform: 'ios' | 'android'): Promise<Outcome<{ subscriptionId: string }>>;
  unregister(subscriptionId: string): Promise<Outcome<true>>;
}

export type IntegrationMap = {
  onRamp: OnRampProvider;
  offRamp: OffRampProvider;
  walletPay: WalletPayProvider;
  swap: SwapProvider;
  fxRates: FxRatesProvider;
  merchantQr: MerchantQrProvider;
  bankPayments: BankPaymentProvider;
  push: PushProvider;
};
