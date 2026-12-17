import { getProvider, integrationStatus, registerProvider, resetProvidersForTests, type OnRampProvider } from '@/integrations';
import { useAppMode } from '@/env/mode';
import { getRampProvider } from '@/services/demoRamp';

afterEach(() => resetProvidersForTests());

describe('integrations', () => {
  it('reports NOT_CONFIGURED outside DEMO when no partner is registered', () => {
    expect(integrationStatus('onRamp', 'TESTNET')).toBe('NOT_CONFIGURED');
    expect(integrationStatus('bankPayments', 'PRODUCTION')).toBe('NOT_CONFIGURED');
  });

  it('marks only demo-capable features as DEMO in DEMO mode', () => {
    expect(integrationStatus('swap', 'DEMO')).toBe('DEMO');
    expect(integrationStatus('push', 'DEMO')).toBe('NOT_CONFIGURED');
  });

  it('returns a NOT_CONFIGURED failure instead of a fake success', async () => {
    const onRamp = getProvider('onRamp');
    const res = await onRamp.createOrder('quote-1', 'apple_pay', 'key-1');
    expect(res).toEqual({ ok: false, error: { code: 'NOT_CONFIGURED', retryable: false } });
    expect(await getProvider('push').register('token', 'ios')).toMatchObject({ ok: false });
  });

  it('becomes READY once a provider is registered', () => {
    const fake: OnRampProvider = {
      id: 'partner',
      supportedMethods: async () => ({ ok: true, value: ['card'] }),
      getQuote: async () => ({ ok: false, error: { code: 'NETWORK', retryable: true } }),
      createOrder: async () => ({ ok: false, error: { code: 'DECLINED', retryable: false } }),
      getOrder: async () => ({ ok: false, error: { code: 'TIMEOUT', retryable: true } }),
    };
    registerProvider('onRamp', fake);
    expect(integrationStatus('onRamp', 'TESTNET')).toBe('READY');
    expect(getProvider('onRamp')).toBe(fake);
  });

  it('offers the demo buy flow only in DEMO', () => {
    useAppMode.setState({ mode: 'TESTNET' });
    expect(getRampProvider()).toBeNull();
    useAppMode.setState({ mode: 'DEMO' });
    expect(getRampProvider()?.id).toBe('demo-ledger');
  });
});
