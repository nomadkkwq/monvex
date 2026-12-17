import type { IntegrationError, IntegrationId, IntegrationMap, Outcome } from './types';

export const NOT_CONFIGURED: IntegrationError = { code: 'NOT_CONFIGURED', retryable: false };

const fail = async <T>(): Promise<Outcome<T>> => ({ ok: false, error: NOT_CONFIGURED });

export function notConfiguredProvider<K extends IntegrationId>(id: K): IntegrationMap[K] {
  const target = { id: `not-configured:${id}` };
  return new Proxy(target, {
    get(obj, prop) {
      if (prop === 'id') return obj.id;
      if (prop === 'then') return undefined;
      return fail;
    },
  }) as unknown as IntegrationMap[K];
}
