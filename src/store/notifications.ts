import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import type { AssetId } from '@/config';
import { persistStorage } from './storage';

export type NoteKind = 'in' | 'out' | 'swap' | 'buy' | 'sell' | 'failed';

export type Note = {
  id: string;
  kind: NoteKind;
  assetId: AssetId;
  raw: string;
  toAssetId?: AssetId;
  toRaw?: string;
  counterparty?: string;
  ts: number;
  read: boolean;
};

type State = {
  items: Note[];
  seen: string[];
  seeded: boolean;
  seededModes: string[];
  enabled: boolean;
  add: (note: Omit<Note, 'ts' | 'read'> & { ts?: number }) => void;
  markAllRead: () => void;
  clear: () => void;
  seed: (hashes: string[], mode?: string) => void;
  markSeen: (hashes: string[]) => void;
  setEnabled: (v: boolean) => void;
  reset: () => void;
};

const initial = { items: [] as Note[], seen: [] as string[], seeded: false, seededModes: [] as string[], enabled: true };

export const useNotifications = create<State>()(
  persist(
    (set) => ({
      ...initial,
      add: (note) =>
        set((s) => (s.items.some((n) => n.id === note.id) ? s : { items: [{ ...note, ts: note.ts ?? Date.now(), read: false }, ...s.items].slice(0, 100) })),
      markAllRead: () => set((s) => ({ items: s.items.map((n) => (n.read ? n : { ...n, read: true })) })),
      clear: () => set({ items: [] }),
      seed: (hashes, mode) => set((s) => ({ seen: [...new Set([...hashes, ...s.seen])].slice(0, 300), seeded: true, seededModes: mode && !s.seededModes.includes(mode) ? [...s.seededModes, mode] : s.seededModes })),
      markSeen: (hashes) => set((s) => ({ seen: [...new Set([...hashes, ...s.seen])].slice(0, 300) })),
      setEnabled: (enabled) => set({ enabled }),
      reset: () => set(initial),
    }),
    { name: 'notifications.v1', storage: persistStorage },
  ),
);

export const useUnreadCount = () => useNotifications((s) => s.items.filter((n) => !n.read).length);
