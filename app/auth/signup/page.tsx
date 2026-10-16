"use client";

import { FormEvent, useState } from "react";
import { createClient } from "@/lib/supabase/client";

export default function SignupPage() {
  const supabase = createClient();

  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [message, setMessage] = useState("");
  const [loading, setLoading] = useState(false);

  async function handleSignup(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    setLoading(true);
    setMessage("");

    try {
      const { error } = await supabase.auth.signUp({
        email,
        password,
        options: {
          emailRedirectTo: new URL("/auth/login", window.location.origin).toString(),
        },
      });

      if (error) {
        setMessage("Unable to create your account. Check your details and try again.");
      } else {
        setMessage("Account created. Check your email to confirm your account.");
      }
    } catch {
      setMessage("Unable to create your account right now. Please try again.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="mx-auto max-w-md px-6 py-20">
      <h1 className="font-display text-4xl">Create your account</h1>

      <p className="mt-3 text-sm opacity-70">
        Create a Propvault account to manage your properties and activity.
      </p>

      <form onSubmit={handleSignup} className="mt-8 space-y-5">
        <div>
          <label htmlFor="email" className="block text-sm">
            Email
          </label>

          <input
            id="email"
            type="email"
            required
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
            minLength={6}
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            className="mt-2 w-full rounded-md border border-white/20 bg-white/5 px-4 py-3"
          />
        </div>

        <button
          type="submit"
          disabled={loading}
          className="w-full rounded-md bg-[var(--pv-gold)] px-4 py-3 font-medium text-[var(--pv-navy)] disabled:opacity-50"
        >
          {loading ? "Creating account..." : "Create account"}
        </button>
      </form>

      {message && <p className="mt-6 text-sm">{message}</p>}
    </main>
  );
}
