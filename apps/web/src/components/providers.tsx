"use client";

import { QueryClient, QueryClientProvider, useQueryClient } from "@tanstack/react-query";
import { createContext, useCallback, useContext, useEffect, useMemo, useState, useSyncExternalStore, type ReactNode } from "react";

import { ApiError, createApiClient } from "@/lib/api/client";
import { endpoints, type Endpoints } from "@/lib/api/endpoints";
import type { AppMode, User } from "@/lib/api/types";
import { createBrowserTokenStore, modeStore } from "@/lib/session";

type AuthState = "loading" | "signed-out" | "signed-in";

interface AppContextValue {
  api: Endpoints;
  mode: AppMode;
  setMode: (mode: AppMode) => void;
  auth: AuthState;
  user: User | null;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string, displayName?: string) => Promise<void>;
  signOut: () => Promise<void>;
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
        setUser(null);
        setAuth("signed-out");
      },
    });
    return { client: apiClient, tokens: store };
  });
  const api = useMemo(() => endpoints(client), [client]);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      if (!tokens.getRefresh() || !(await client.refresh())) {
        if (!cancelled) setAuth("signed-out");
        return;
      }
      try {
        const me = await api.me();
        if (!cancelled) {
          setUser(me);
          setAuth("signed-in");
        }
      } catch {
        if (!cancelled) setAuth("signed-out");
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [api, client, tokens]);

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
    () => ({ api, mode, setMode, auth, user, signIn, signUp, signOut, setUser }),
    [api, mode, setMode, auth, user, signIn, signUp, signOut],
  );
  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}
