import { useEffect } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { isDemo } from '@/env/mode';
import { CONFIRM_MS, subscribeLedger } from './ledger';

export function useLedgerSync() {
  const client = useQueryClient();

  useEffect(() => {
    if (!isDemo()) return;
    const timers = new Set<ReturnType<typeof setTimeout>>();
    const refresh = () => {
      client.invalidateQueries({ queryKey: ['balance'] });
      client.invalidateQueries({ queryKey: ['history'] });
      client.invalidateQueries({ queryKey: ['fee'] });
    };
    const unsubscribe = subscribeLedger(() => {
      refresh();
      const timer = setTimeout(() => {
        timers.delete(timer);
        refresh();
      }, CONFIRM_MS + 300);
      timers.add(timer);
    });
    return () => {
      unsubscribe();
      timers.forEach(clearTimeout);
    };
  }, [client]);
}
