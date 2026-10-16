"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

export default function LoginPage() {
  const router = useRouter();
  const supabase = useMemo(() => createClient(), []);

  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [message, setMessage] = useState("");
  const [loading, setLoading] = useState(false);
  const [checkingSession, setCheckingSession] = useState(true);

  useEffect(() => {
    let active = true;

    async function redirectAuthenticatedUser() {
      try {
        const {
          data: { user },
        } = await supabase.auth.getUser();

        if (active && user) {
          router.replace("/account");
        }
      } catch {
        if (active) {
          setMessage("Unable to verify your current session. Please sign in again.");
        }
      } finally {
        if (active) {
          setCheckingSession(false);
        }
      }
    }

    void redirectAuthenticatedUser();

    return () => {
      active = false;
    };
  }, [router, supabase]);

  async function handleLogin(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    setLoading(true);
    setMessage("");

    try {
      const { data, error } = await supabase.auth.signInWithPassword({
        email,
        password,
      });

      if (error) {
        setMessage(
          "Unable to sign in with those credentials. Check your email and password and try again.",
        );
      } else if (!data.session) {
        setMessage("Sign in could not be completed. Please try again.");
      } else {
        router.replace("/account");
      }
    } catch {
      setMessage("Unable to sign in right now. Please try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="mx-auto max-w-md px-6 py-20">
      <h1 className="font-display text-4xl">Welcome back</h1>

      <p className="mt-3 text-sm opacity-70">
        Sign in to your Propvault account.
      </p>

      <form onSubmit={handleLogin} className="mt-8 space-y-5">
        <div>
          <label htmlFor="email" className="block text-sm">
            Email
          </label>

          <input
            id="email"
            type="email"
            required
            disabled={loading || checkingSession}
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            className="mt-2 w-full rounded-md border border-white/20 bg-white/5 px-4 py-3"
          />
        </div>

        <div>
          <label htmlFor="password" className="block text-sm">
            Password
          </label>

          <input
            id="password"
            type="password"
            required
            disabled={loading || checkingSession}
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            className="mt-2 w-full rounded-md border border-white/20 bg-white/5 px-4 py-3"
          />
        </div>

        <button
          type="submit"
          disabled={loading || checkingSession}
          className="w-full rounded-md bg-[var(--pv-gold)] px-4 py-3 font-medium text-[var(--pv-navy)] disabled:opacity-50"
        >
          {checkingSession
            ? "Checking session..."
            : loading
              ? "Signing in..."
              : "Sign in"}
        </button>
      </form>

      {message && <p className="mt-6 text-sm">{message}</p>}
    </main>
  );
}
