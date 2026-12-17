import { assetsForMode } from '@/config';
import { ENVIRONMENTS, productionBlockers } from '@/env/environments';
import { parseMode, resolveMode, useAppMode } from '@/env/mode';

describe('app modes', () => {
  it('parses only known modes', () => {
    expect(parseMode('demo')).toBe('DEMO');
    expect(parseMode('TESTNET')).toBe('TESTNET');
    expect(parseMode('mainnet')).toBeNull();
    expect(parseMode(undefined)).toBeNull();
  });

  it('never resolves to PRODUCTION while blockers remain', () => {
    expect(resolveMode('PRODUCTION', 'TESTNET')).toBe('TESTNET');
    expect(resolveMode('PRODUCTION', 'PRODUCTION')).toBe('TESTNET');
    expect(resolveMode(null, 'DEMO')).toBe('DEMO');
  });

  it('refuses to switch to PRODUCTION', async () => {
    useAppMode.setState({ mode: 'TESTNET' });
    await expect(useAppMode.getState().setMode('PRODUCTION')).resolves.toEqual({ ok: false, reason: 'PRODUCTION_BLOCKED' });
    expect(useAppMode.getState().mode).toBe('TESTNET');
    await expect(useAppMode.getState().setMode('DEMO')).resolves.toEqual({ ok: true });
    expect(useAppMode.getState().mode).toBe('DEMO');
  });

  it('keeps PRODUCTION blocked even with a backend URL and a confirmed bundle id', () => {
    const blockers = productionBlockers({ EXPO_PUBLIC_API_URL: 'https://api.example.com', EXPO_PUBLIC_BUNDLE_ID_CONFIRMED: '1' });
    expect(blockers).not.toContain('backend');
    expect(blockers).not.toContain('bundleId');
    expect(blockers).toEqual(expect.arrayContaining(['mainnetConfig', 'licensedPartners', 'keyProtection', 'securityAudit', 'legal']));
  });

  it('allows demo operations and simulated data only in DEMO', () => {
    expect(ENVIRONMENTS.DEMO).toMatchObject({ demoOperations: true, simulatedLedger: true, realTransactions: false, explorerLinks: false });
    expect(ENVIRONMENTS.TESTNET).toMatchObject({ demoOperations: false, simulatedLedger: false, syntheticMarketData: false, networkTier: 'testnet' });
    expect(ENVIRONMENTS.PRODUCTION).toMatchObject({ demoOperations: false, networkTier: 'mainnet' });
  });

  it('shows the demo-only ERC-20 USDT only in DEMO', () => {
    expect(assetsForMode(true).map((a) => a.id)).toContain('usdt-sepolia');
    expect(assetsForMode(false).map((a) => a.id)).not.toContain('usdt-sepolia');
  });
});

describe('mode-scoped caches', () => {
  it('tags cached balances and pending transfers with the mode they came from', () => {
    const { useWallet } = require('@/store/wallet');
    useAppMode.setState({ mode: 'DEMO' });
    useWallet.getState().setBalance('usdt-nile', 5n);
    useWallet.getState().addPending({ hash: 'h', assetId: 'usdt-nile', direction: 'out', raw: '1', counterparty: 'T', timestamp: Date.now(), status: 'pending', local: true });
    expect(useWallet.getState().balances['usdt-nile']).toMatchObject({ raw: '5', mode: 'DEMO' });
    expect(useWallet.getState().pending[0].mode).toBe('DEMO');
  });
});
