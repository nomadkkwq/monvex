import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { persistStorage } from './storage';

export type SecurityEventKind = 'created' | 'unlock_pin' | 'unlock_bio' | 'pin_failed' | 'pin_changed' | 'seed_viewed' | 'bio_on' | 'bio_off';

export type SecurityEvent = { id: string; kind: SecurityEventKind; ts: number };

type State = {
  events: SecurityEvent[];
  log: (kind: SecurityEventKind) => void;
  reset: () => void;
};

export const useSecurityLog = create<State>()(
  persist(
    (set) => ({
      events: [],
      log: (kind) => set((s) => ({ events: [{ id: `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`, kind, ts: Date.now() }, ...s.events].slice(0, 50) })),
      reset: () => set({ events: [] }),
    }),
    { name: 'security-log.v1', storage: persistStorage },
  ),
);

export const logSecurity = (kind: SecurityEventKind) => useSecurityLog.getState().log(kind);
