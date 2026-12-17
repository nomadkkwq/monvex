import { useEffect } from 'react';
import { useTranslation } from 'react-i18next';
import { getAsset } from '@/config';
import { fromBaseUnits } from '@/core/amount';
import { isInternalCounterparty } from '@/demo/ledger';
import { getMode } from '@/env/mode';
import { useNotifications } from '@/store/notifications';
import { useSession } from '@/store/session';
import { useToast } from '@/ui/components';
import { haptics } from '@/ui/haptics';
import { isSpam, useHistory } from './history';

export function useActivityWatcher() {
  const { t } = useTranslation();
  const toast = useToast();
  const { items, loading } = useHistory();

  const incoming = items.filter((tx) => tx.direction === 'in' && !tx.local && !isInternalCounterparty(tx.counterparty) && !isSpam(tx));
  const key = incoming.map((tx) => tx.hash).join(',');

  useEffect(() => {
    if (loading) return;
    const store = useNotifications.getState();
    const hashes = incoming.map((tx) => tx.hash);
    const mode = getMode();
    if (!(store.seededModes ?? []).includes(mode)) {
      store.seed(hashes, mode);
      return;
    }
    const seen = new Set(store.seen);
    const fresh = incoming.filter((tx) => !seen.has(tx.hash) && tx.status !== 'failed');
    if (!fresh.length) return;
    store.markSeen(fresh.map((tx) => tx.hash));
    if (!store.enabled) return;
    for (const tx of fresh) store.add({ id: `in:${tx.hash}`, kind: 'in', assetId: tx.assetId, raw: tx.raw, counterparty: tx.counterparty, ts: tx.timestamp });
    if (!useSession.getState().unlocked) return;
    const first = fresh[0];
    const asset = getAsset(first.assetId)!;
    haptics.success();
    toast(t('notifications.received', { amount: fromBaseUnits(BigInt(first.raw), asset.decimals), symbol: asset.symbol }));
  }, [key, loading]);
}
