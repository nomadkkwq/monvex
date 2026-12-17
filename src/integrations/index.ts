import type { AppMode } from '@/env/mode';
import { getMode } from '@/env/mode';
import { notConfiguredProvider } from './notConfigured';
import type { IntegrationId, IntegrationMap, IntegrationStatus } from './types';

export * from './types';
export { NOT_CONFIGURED } from './notConfigured';

export const INTEGRATION_IDS: IntegrationId[] = ['onRamp', 'offRamp', 'walletPay', 'swap', 'fxRates', 'merchantQr', 'bankPayments', 'push'];

export const DEMO_CAPABLE: ReadonlySet<IntegrationId> = new Set<IntegrationId>(['onRamp', 'offRamp', 'walletPay', 'swap']);

export const REQUIRES_LICENSED_PARTNER: ReadonlySet<IntegrationId> = new Set<IntegrationId>(['onRamp', 'offRamp', 'walletPay', 'bankPayments', 'merchantQr']);

const configured: Partial<IntegrationMap> = {};

export function registerProvider<K extends IntegrationId>(id: K, provider: IntegrationMap[K]) {
  configured[id] = provider;
}

export function integrationStatus(id: IntegrationId, mode: AppMode = getMode()): IntegrationStatus {
  if (mode === 'DEMO') return DEMO_CAPABLE.has(id) ? 'DEMO' : 'NOT_CONFIGURED';
  return configured[id] ? 'READY' : 'NOT_CONFIGURED';
}

export function getProvider<K extends IntegrationId>(id: K): IntegrationMap[K] {
  return (configured[id] as IntegrationMap[K] | undefined) ?? notConfiguredProvider(id);
}

export const resetProvidersForTests = () => {
  for (const k of INTEGRATION_IDS) delete configured[k];
};
