import type { AppMode } from './mode';

export type NetworkTier = 'testnet' | 'mainnet';

export type EnvironmentConfig = {
  mode: AppMode;
  networkTier: NetworkTier;
  simulatedLedger: boolean;
  demoOperations: boolean;
  realTransactions: boolean;
  explorerLinks: boolean;
  syntheticMarketData: boolean;
  backendUrl: string | null;
};

const backendUrl = (process.env.EXPO_PUBLIC_API_URL ?? '').trim() || null;

export const ENVIRONMENTS: Record<AppMode, EnvironmentConfig> = {
  DEMO: {
    mode: 'DEMO',
    networkTier: 'testnet',
    simulatedLedger: true,
    demoOperations: true,
    realTransactions: false,
    explorerLinks: false,
    syntheticMarketData: true,
    backendUrl: null,
  },
  TESTNET: {
    mode: 'TESTNET',
    networkTier: 'testnet',
    simulatedLedger: false,
    demoOperations: false,
    realTransactions: true,
    explorerLinks: true,
    syntheticMarketData: false,
    backendUrl,
  },
  PRODUCTION: {
    mode: 'PRODUCTION',
    networkTier: 'mainnet',
    simulatedLedger: false,
    demoOperations: false,
    realTransactions: true,
    explorerLinks: true,
    syntheticMarketData: false,
    backendUrl,
  },
};

export type ProductionBlocker =
  | 'mainnetConfig'
  | 'backend'
  | 'licensedPartners'
  | 'keyProtection'
  | 'securityAudit'
  | 'bundleId'
  | 'legal';

export const MAINNET_NETWORKS_CONFIGURED = false;
export const HARDWARE_BOUND_KEYS = false;
export const SECURITY_AUDIT_PASSED = false;
export const LEGAL_APPROVAL = false;

export function productionBlockers(env: Record<string, string | undefined> = process.env): ProductionBlocker[] {
  const blockers: ProductionBlocker[] = [];
  if (!MAINNET_NETWORKS_CONFIGURED) blockers.push('mainnetConfig');
  if (!(env.EXPO_PUBLIC_API_URL ?? '').trim()) blockers.push('backend');
  blockers.push('licensedPartners');
  if (!HARDWARE_BOUND_KEYS) blockers.push('keyProtection');
  if (!SECURITY_AUDIT_PASSED) blockers.push('securityAudit');
  if (env.EXPO_PUBLIC_BUNDLE_ID_CONFIRMED !== '1') blockers.push('bundleId');
  if (!LEGAL_APPROVAL) blockers.push('legal');
  return blockers;
}

export const isProductionReady = () => productionBlockers().length === 0;
