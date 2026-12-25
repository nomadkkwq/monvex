"use client";

import { QueryClient, QueryClientProvider, useQueryClient } from "@tanstack/react-query";
import { createContext, useCallback, useContext, useEffect, useMemo, useState, useSyncExternalStore, type ReactNode } from "react";

import { ApiError, createApiClient } from "@/lib/api/client";
import { endpoints, type Endpoints } from "@/lib/api/endpoints";
import type { AppMode, User } from "@/lib/api/types";
import { createBrowserTokenStore, modeStore } from "@/lib/session";

/** "unavailable": a session is stored, but the API could not be reached to restore it. */
type AuthState = "loading" | "signed-out" | "signed-in" | "unavailable";

interface AppContextValue {
  api: Endpoints;
  mode: AppMode;
  setMode: (mode: AppMode) => void;
  auth: AuthState;
  user: User | null;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string, displayName?: string) => Promise<void>;
  signOut: () => Promise<void>;
  /** Tries again after "unavailable". */
  restore: () => void;
  setUser: (user: User) => void;
}

const AppContext = createContext<AppContextValue | null>(null);

export function useApp(): AppContextValue {
  const ctx = useContext(AppContext);
  if (!ctx) throw new Error("useApp must be used inside <AppProviders>");
  return ctx;
}

function makeQueryClient() {
  return new QueryClient({
    defaultOptions: {
      queries: {
        staleTime: 30_000,
        refetchOnWindowFocus: false,
        retry: (count, error) => !(error instanceof ApiError && !error.retryable) && count < 2,
      },
    },
  });
}

export function AppProviders({ children }: { children: ReactNode }) {
  const [queryClient] = useState(makeQueryClient);
  return (
    <QueryClientProvider client={queryClient}>
      <SessionProvider>{children}</SessionProvider>
    </QueryClientProvider>
  );
}

function SessionProvider({ children }: { children: ReactNode }) {
  const queryClient = useQueryClient();
  const mode = useSyncExternalStore(modeStore.subscribe, modeStore.get, modeStore.getServer);
  const [auth, setAuth] = useState<AuthState>("loading");
  const [user, setUser] = useState<User | null>(null);

  const [{ client, tokens }] = useState(() => {
    const store = createBrowserTokenStore();
    const apiClient = createApiClient({
      tokens: store,
      getMode: modeStore.get,
      onSessionExpired: () => {
        queryClient.clear(); // the next person to sign in here must not see this account's data
        setUser(null);
        setAuth("signed-out");
      },
    });
    return { client: apiClient, tokens: store };
  });
  const api = useMemo(() => endpoints(client), [client]);

  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let cancelled = false;
    (async () => {
      let next: AuthState = "signed-out";
      try {
        if (tokens.getRefresh() && (await client.refresh())) {
          const me = await api.me();
          if (cancelled) return;
          setUser(me);
          next = "signed-in";
        }
      } catch {
        if (tokens.getRefresh()) next = "unavailable";
      }
      if (!cancelled) setAuth(next);
    })();
    return () => {
      cancelled = true;
    };
  }, [api, client, tokens, attempt]);

  const restore = useCallback(() => {
    setAuth("loading");
    setAttempt((n) => n + 1);
  }, []);

  const setMode = useCallback(
    (next: AppMode) => {
      modeStore.set(next);
      // Records of different modes never mix: drop everything cached for the previous mode.
      queryClient.removeQueries();
    },
    [queryClient],
  );

  const signIn = useCallback(
    async (email: string, password: string) => {
      const pair = await api.login(email, password);
      tokens.save(pair);
      setUser(pair.user);
      setAuth("signed-in");
    },
    [api, tokens],
  );

  const signUp = useCallback(
    async (email: string, password: string, displayName?: string) => {
      const pair = await api.register(email, password, displayName);
      tokens.save(pair);
      setUser(pair.user);
      setAuth("signed-in");
    },
    [api, tokens],
  );

  const signOut = useCallback(async () => {
    try {
      await api.logout();
    } catch {
      // The session is dropped locally either way.
    }
    tokens.clear();
    queryClient.clear();
    setUser(null);
    setAuth("signed-out");
  }, [api, queryClient, tokens]);

  const value = useMemo<AppContextValue>(
    () => ({ api, mode, setMode, auth, user, signIn, signUp, signOut, restore, setUser }),
    [api, mode, setMode, auth, user, signIn, signUp, signOut, restore],
  );
  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}
