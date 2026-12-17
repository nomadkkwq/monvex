import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import type { ChainId } from '@/config';
import { persistStorage } from './storage';

export type Contact = { id: string; name: string; chain: ChainId; address: string; createdAt: number };

type State = {
  contacts: Contact[];
  add: (c: Omit<Contact, 'id' | 'createdAt'>) => Contact;
  update: (id: string, patch: Partial<Pick<Contact, 'name' | 'address' | 'chain'>>) => void;
  remove: (id: string) => void;
  reset: () => void;
};

const sameAddress = (chain: ChainId, a: string, b: string) => (chain === 'tron' ? a === b : a.toLowerCase() === b.toLowerCase());

export const useContacts = create<State>()(
  persist(
    (set, get) => ({
      contacts: [],
      add: (c) => {
        const existing = get().contacts.find((x) => x.chain === c.chain && sameAddress(c.chain, x.address, c.address));
        if (existing) {
          set((s) => ({ contacts: s.contacts.map((x) => (x.id === existing.id ? { ...x, name: c.name } : x)) }));
          return { ...existing, name: c.name };
        }
        const contact: Contact = { ...c, id: `${Date.now().toString(36)}${Math.floor(Math.random() * 1e6).toString(36)}`, createdAt: Date.now() };
        set((s) => ({ contacts: [contact, ...s.contacts] }));
        return contact;
      },
      update: (id, patch) => set((s) => ({ contacts: s.contacts.map((x) => (x.id === id ? { ...x, ...patch } : x)) })),
      remove: (id) => set((s) => ({ contacts: s.contacts.filter((x) => x.id !== id) })),
      reset: () => set({ contacts: [] }),
    }),
    { name: 'contacts.v1', storage: persistStorage },
  ),
);

export const findContact = (contacts: Contact[], chain: ChainId, address: string) =>
  contacts.find((c) => c.chain === chain && sameAddress(chain, c.address, address));

export const CHAIN_LABEL: Record<ChainId, string> = { tron: 'TRON', eth: 'Ethereum', btc: 'Bitcoin' };
