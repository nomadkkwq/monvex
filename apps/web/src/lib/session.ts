import type { TokenStore } from "./api/client";
import type { AppMode, TokenPair } from "./api/types";

// Token handling for the web dashboard.
// - The access token (15 min) lives only in memory.
// - The rotating refresh token lives in sessionStorage: it survives a reload but not closing the tab, and it is never
//   shared with other tabs. It is still readable by script on this origin: the site loads no third-party scripts and
//   sets a Content-Security-Policy meta tag, but that policy allows 'unsafe-inline' scripts (the static export emits
//   inline scripts), so it limits rather than prevents XSS. See docs/SECURITY.md. The web app never holds wallet keys
//   or seed phrases.
const REFRESH_KEY = "monvex.rt";
const MODE_KEY = "monvex.mode";

function storage(kind: "session" | "local"): Storage | null {
  if (typeof window === "undefined") return null;
  try {
    return kind === "session" ? window.sessionStorage : window.localStorage;
  } catch {
    return null;
  }
}

export function createBrowserTokenStore(): TokenStore {
  let access: string | null = null;
  return {
    getAccess: () => access,
    getRefresh: () => storage("session")?.getItem(REFRESH_KEY) ?? null,
    save(tokens: TokenPair) {
      access = tokens.access_token;
      storage("session")?.setItem(REFRESH_KEY, tokens.refresh_token);
    },
    clear() {
      access = null;
      storage("session")?.removeItem(REFRESH_KEY);
    },
  };
}

export const WEB_MODES: AppMode[] = ["TESTNET", "DEMO"];

export function loadMode(): AppMode {
  const saved = storage("local")?.getItem(MODE_KEY);
  return saved === "DEMO" || saved === "TESTNET" ? saved : "TESTNET";
}

export function saveMode(mode: AppMode): void {
  storage("local")?.setItem(MODE_KEY, mode);
}

/** The selected mode as an external store (read with useSyncExternalStore). The server render and hydration always
 * use TESTNET; the saved choice applies right after hydration, so markup never mismatches. */
const listeners = new Set<() => void>();
let currentMode: AppMode | null = null;

export const modeStore = {
  get(): AppMode {
    currentMode ??= loadMode();
    return currentMode;
  },
  getServer(): AppMode {
    return "TESTNET";
  },
  set(mode: AppMode): void {
    currentMode = mode;
    saveMode(mode);
    for (const listener of listeners) listener();
  },
  subscribe(listener: () => void): () => void {
    listeners.add(listener);
    return () => {
      listeners.delete(listener);
    };
  },
};
