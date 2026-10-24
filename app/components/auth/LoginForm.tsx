"use client";

import Image from "next/image";
import Link from "next/link";
import { useEffect, useMemo, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { authPathWithNext, confirmationCallbackUrl } from "@/lib/auth/redirects";
import { createClient } from "@/lib/supabase/client";
import loginBackground from "@/assets/images/background/login_background.png";

function loginErrorMessage(code: string | undefined) {
  switch (code) {
    case "email_not_confirmed":
      return "This email still needs confirmation. Open the newest confirmation email, or request another one below.";
    case "invalid_credentials":
      return "The email or password was not recognized. Check both and try again.";
    case "user_banned":
      return "This account is currently unavailable. Contact Propvault support for help.";
    case "over_request_rate_limit":
    case "over_email_send_rate_limit":
      return "Too many attempts were made. Wait a little while, then try again.";
    default:
      return "We couldn't sign you in. Check your details and try again.";
  }
}

const inputClass = "mt-2 min-h-12 w-full rounded-lg border border-[#d9d4c9] bg-white px-4 text-sm text-[#172f35] outline-none transition focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40 disabled:bg-[#f2f0ea]";

export default function LoginForm({ nextPath, initialNotice }: { nextPath: string; initialNotice?: string }) {
  const router = useRouter();
  const supabase = useMemo(() => createClient(), []);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [message, setMessage] = useState(initialNotice ?? "");
  const [messageIsError, setMessageIsError] = useState(Boolean(initialNotice));
  const [checkingSession, setCheckingSession] = useState(true);
  const [loading, setLoading] = useState(false);
  const [resending, setResending] = useState(false);
  const [canResend, setCanResend] = useState(false);

  useEffect(() => {
    let active = true;
    async function verifySession() {
      try {
        const { data: { user }, error } = await supabase.auth.getUser();
        if (!active) return;
        if (user) {
          router.replace(nextPath);
          router.refresh();
        } else if (error) {
          setMessage("We couldn't verify an existing session. Sign in again to continue.");
          setMessageIsError(true);
        }
      } catch {
        if (active) {
          setMessage("We couldn't reach the account service to verify a session. You can try signing in again.");
          setMessageIsError(true);
        }
      } finally {
        if (active) setCheckingSession(false);
      }
    }
    void verifySession();
    return () => { active = false; };
  }, [nextPath, router, supabase]);

  async function handleLogin(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setLoading(true);
    setMessage("");
    setCanResend(false);
    try {
      const { data, error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
      if (error) {
        setMessage(loginErrorMessage(error.code));
        setMessageIsError(true);
        setCanResend(error.code === "email_not_confirmed");
      } else if (!data.session || !data.user) {
        setMessage("The account service did not establish a signed-in session. Please try again.");
        setMessageIsError(true);
      } else {
        router.replace(nextPath);
        router.refresh();
      }
    } catch {
      setMessage("Propvault couldn't reach the account service. Check your connection and try again.");
      setMessageIsError(true);
    } finally {
      setLoading(false);
    }
  }

  async function resendConfirmation() {
    setResending(true);
    setMessage("");
    try {
      const { error } = await supabase.auth.resend({
        type: "signup",
        email: email.trim(),
        options: { emailRedirectTo: confirmationCallbackUrl(window.location.origin, nextPath) },
      });
      if (error) {
        setMessage(loginErrorMessage(error.code));
        setMessageIsError(true);
      } else {
        setMessage("If this address has an account awaiting confirmation, a new link has been sent. Use the newest message; older links may have expired.");
        setMessageIsError(false);
      }
    } catch {
      setMessage("We couldn't request a new confirmation email. Please try again shortly.");
      setMessageIsError(true);
    } finally {
      setResending(false);
    }
  }

  return (
    <main className="relative isolate flex min-h-[calc(100svh-5rem)] items-center justify-center overflow-hidden px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <Image
        src={loginBackground}
        alt=""
        fill
        priority
        sizes="100vw"
        className="-z-20 object-cover object-center"
      />
      <div aria-hidden="true" className="absolute inset-0 -z-10 bg-gradient-to-br from-[#0b1f26]/55 via-[#0b1f26]/25 to-[#0b1f26]/45" />
      <section className="relative z-10 mx-auto w-full max-w-xl rounded-2xl border border-white/70 bg-white/95 p-6 shadow-[0_20px_60px_rgba(11,31,38,0.2)] backdrop-blur-xl sm:p-10">
        <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Your Propvault account</p>
        <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Welcome back.</h1>
        <p className="mt-3 text-sm leading-6 text-[#58676a]">Sign in to continue where you left off.</p>

        <form onSubmit={handleLogin} className="mt-8 space-y-5">
          <label htmlFor="login-email" className="block text-sm font-medium text-[#263c42]">Email address
            <input id="login-email" name="email" type="email" autoComplete="email" required value={email} onChange={(event) => setEmail(event.target.value)} className={inputClass} disabled={loading || checkingSession || resending} />
          </label>
          <label htmlFor="login-password" className="block text-sm font-medium text-[#263c42]">Password
            <input id="login-password" name="password" type="password" autoComplete="current-password" required value={password} onChange={(event) => setPassword(event.target.value)} className={inputClass} disabled={loading || checkingSession || resending} />
          </label>
          <button type="submit" disabled={loading || checkingSession || resending} className="inline-flex min-h-12 w-full items-center justify-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">
            {checkingSession ? "Checking your session…" : loading ? "Signing in…" : "Sign in"}
          </button>
        </form>

        {message && <div role={messageIsError ? "alert" : "status"} aria-live="polite" className={`mt-5 rounded-xl border px-4 py-3 text-sm leading-6 ${messageIsError ? "border-red-200 bg-red-50 text-red-800" : "border-[#c9d9c8] bg-[#f0f6ee] text-[#355640]"}`}>{message}</div>}
        {canResend && <button type="button" onClick={resendConfirmation} disabled={loading || resending} className="mt-3 min-h-10 rounded-md text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:opacity-50">{resending ? "Requesting another email…" : "Send another confirmation email"}</button>}

        <p className="mt-7 border-t border-[#ece8df] pt-5 text-sm text-[#58676a]">New to Propvault? <Link href={authPathWithNext("/auth/signup", nextPath)} className="font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Create an account</Link></p>
      </section>
    </main>
  );
}
