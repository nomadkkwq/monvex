import { create } from 'zustand';
import type { AssetId } from '@/config';
import type { FeeEstimate } from '@/core/types';

export type SendDraft = { assetId: AssetId; to: string; amount: string };
export type SendIntent = SendDraft & { fee: FeeEstimate; authorizedAt: number };

type SendState = {
  draft: SendDraft | null;
  scanned: { assetId: AssetId; value: string } | null;
  intent: SendIntent | null;
  setDraft: (d: SendDraft | null) => void;
  setScanned: (s: { assetId: AssetId; value: string } | null) => void;
  setIntent: (i: SendIntent) => void;
  peekIntent: () => SendIntent | null;
  takeIntent: () => SendIntent | null;
};

const INTENT_TTL_MS = 120_000;

export const useSend = create<SendState>((set, get) => ({
  draft: null,
  scanned: null,
  intent: null,
  setDraft: (draft) => set({ draft }),
  setScanned: (scanned) => set({ scanned }),
  setIntent: (intent) => set({ intent }),
  peekIntent: () => {
    const i = get().intent;
    return i && Date.now() - i.authorizedAt < INTENT_TTL_MS ? i : null;
  },
  takeIntent: () => {
    const i = get().intent;
    set({ intent: null });
    return i && Date.now() - i.authorizedAt < INTENT_TTL_MS ? i : null;
  },
}));

export function parseScanned(data: string): string {
  const s = data.trim();
  const m = s.match(/^(?:ethereum|tron|bitcoin):(?:pay-)?([^@?/]+)/i);
  return m ? m[1] : s;
}
