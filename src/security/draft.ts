let draftMnemonic: string | null = null;
let draftPin: string | null = null;
let regenerated = false;

export const onboardingDraft = {
  setMnemonic(m: string, isRegenerated = false) {
    draftMnemonic = m;
    regenerated = isRegenerated;
  },
  wasRegenerated: () => regenerated,
  clearRegenerated() {
    regenerated = false;
  },
  peekWords(): string[] | null {
    return draftMnemonic ? draftMnemonic.split(' ') : null;
  },
  hasMnemonic: () => draftMnemonic !== null,
  takeMnemonic(): string | null {
    const m = draftMnemonic;
    draftMnemonic = null;
    return m;
  },
  setPin(pin: string) {
    draftPin = pin;
  },
  peekPin: () => draftPin,
  takePin(): string | null {
    const p = draftPin;
    draftPin = null;
    return p;
  },
  clear() {
    draftMnemonic = null;
    draftPin = null;
    regenerated = false;
  },
};
