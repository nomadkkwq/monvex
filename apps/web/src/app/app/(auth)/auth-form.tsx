"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState, type FormEvent } from "react";

import { Logo } from "@/components/logo";
import { useApp } from "@/components/providers";
import { errorMessage } from "@/components/ui";
import { ApiError } from "@/lib/api/client";

import styles from "./auth.module.css";

export function AuthForm({ kind }: { kind: "login" | "register" }) {
  const { auth, signIn, signUp } = useApp();
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [name, setName] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (auth === "signed-in") router.replace("/app/");
  }, [auth, router]);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      if (kind === "login") await signIn(email.trim(), password);
      else await signUp(email.trim(), password, name.trim() || undefined);
    } catch (err) {
      if (err instanceof ApiError && err.code === "INVALID_CREDENTIALS") setError("E-mail or password is incorrect.");
      else if (err instanceof ApiError && err.code === "EMAIL_TAKEN") setError("An account with this e-mail exists.");
      else setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  const isLogin = kind === "login";
  return (
    <main id="main" className={styles.page}>
      <Link prefetch={false} href="/" className={styles.brand}>
        <Logo />
        <span>MONVEX</span>
      </Link>
      <form className={`card ${styles.card}`} onSubmit={submit} noValidate>
        <div>
          <h1 className={styles.title}>{isLogin ? "Sign in" : "Create your account"}</h1>
          <p className="muted">
            {isLogin
              ? "Manage payment requests and follow verified transactions."
              : "Your account never holds keys. Your wallet stays on your phone."}
          </p>
        </div>
        {!isLogin ? (
          <div className="field">
            <label htmlFor="name">Display name (optional)</label>
            <input id="name" className="input" autoComplete="nickname" value={name} maxLength={80} onChange={(e) => setName(e.target.value)} />
          </div>
        ) : null}
        <div className="field">
          <label htmlFor="email">E-mail</label>
          <input
            id="email"
            className="input"
            type="email"
            autoComplete="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
        </div>
        <div className="field">
          <label htmlFor="password">Password</label>
          <input
            id="password"
            className="input"
            type="password"
            autoComplete={isLogin ? "current-password" : "new-password"}
            required
            minLength={isLogin ? undefined : 12}
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            aria-describedby={isLogin ? undefined : "password-hint"}
          />
          {!isLogin ? (
            <span id="password-hint" className="field-hint">
              At least 12 characters. Never reuse your wallet PIN or recovery phrase.
            </span>
          ) : null}
        </div>
        {error ? (
          <p className="field-error" role="alert">
            {error}
          </p>
        ) : null}
        <button type="submit" className="btn btn-primary" disabled={busy || !email || !password}>
          {busy ? "Please wait…" : isLogin ? "Sign in" : "Create account"}
        </button>
        <p className="muted" style={{ fontSize: 14, textAlign: "center" }}>
          {isLogin ? (
            <>
              New to MONVEX? <Link prefetch={false} href="/app/register/" style={{ color: "var(--accent)" }}>Create an account</Link>
            </>
          ) : (
            <>
              Already registered? <Link prefetch={false} href="/app/login/" style={{ color: "var(--accent)" }}>Sign in</Link>
            </>
          )}
        </p>
      </form>
    </main>
  );
}
