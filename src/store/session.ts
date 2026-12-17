import { create } from 'zustand';

type SessionState = {
  walletExists: boolean | null;
  unlocked: boolean;
  setWalletExists: (v: boolean) => void;
  unlock: () => void;
  lock: () => void;
};

export const useSession = create<SessionState>((set) => ({
  walletExists: null,
  unlocked: false,
  setWalletExists: (walletExists) => set({ walletExists }),
  unlock: () => set({ unlocked: true }),
  lock: () => set({ unlocked: false }),
}));
