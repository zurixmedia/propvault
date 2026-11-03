"use client";

import Link from "next/link";
import { useMemo, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { authPathWithNext, confirmationCallbackUrl } from "@/lib/auth/redirects";
import { createClient } from "@/lib/supabase/client";
import AccountBackdrop from "@/app/components/auth/AccountBackdrop";

function signupErrorMessage(code: string | undefined) {
  switch (code) {
    case "email_exists":
    case "user_already_exists":
      return "This email may already have an account. Try signing in instead.";
    case "invalid_email":
    case "email_address_invalid":
      return "Enter a valid email address.";
    case "weak_password":
    case "password_too_short":
      return "Choose a stronger password that meets your account's password requirements.";
    case "over_email_send_rate_limit":
    case "over_request_rate_limit":
      return "Too many attempts were made. Wait a little while, then try again.";
    default:
      return "We couldn't submit your registration. Check your details and try again.";
  }
}

const inputClass = "mt-2 min-h-12 w-full rounded-lg border border-[#d9d4c9] bg-white px-4 text-sm text-[#172f35] outline-none transition focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40 disabled:bg-[#f2f0ea]";

export default function SignupForm({ nextPath }: { nextPath: string }) {
  const router = useRouter();
  const supabase = useMemo(() => createClient(), []);
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [agreedToTerms, setAgreedToTerms] = useState(false);
  const [notice, setNotice] = useState<{ type: "success" | "error"; text: string } | null>(null);
  const [confirmationAvailable, setConfirmationAvailable] = useState(false);
  const [loading, setLoading] = useState(false);
  const [resending, setResending] = useState(false);

  async function handleSignup(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const name = fullName.trim();
    const normalizedEmail = email.trim();
    if (name.length < 2) {
      setNotice({ type: "error", text: "Enter your name so we can complete your account profile." });
      return;
    }
    if (name.length > 120) {
      setNotice({ type: "error", text: "Keep your name to 120 characters or fewer." });
      return;
    }

    setLoading(true);
    setNotice(null);
    setConfirmationAvailable(false);
    try {
      const { data, error } = await supabase.auth.signUp({
        email: normalizedEmail,
        password,
        options: {
          emailRedirectTo: confirmationCallbackUrl(window.location.origin, nextPath),
          data: { full_name: name },
        },
      });

      if (error) {
        setNotice({ type: "error", text: signupErrorMessage(error.code) });
      } else if (data.session && data.user) {
        const { data: savedProfile, error: profileError } = await supabase
          .from("profiles")
          .update({ full_name: name })
          .eq("id", data.user.id)
          .select("id")
          .maybeSingle();

        if (profileError || !savedProfile) {
          setNotice({ type: "error", text: "Your account is active, but your name could not be saved. Open your account to finish your profile." });
          return;
        }
        router.replace(nextPath);
        router.refresh();
      } else if (data.user) {
        setNotice({ type: "success", text: `Registration received for ${normalizedEmail}. Email confirmation is required before you can sign in. Check your inbox and spam folder for the latest Propvault message. If this address already has an account, sign in instead.` });
        setConfirmationAvailable(true);
      } else {
        setNotice({ type: "error", text: "We couldn't confirm the registration request. Please try again." });
      }
    } catch {
      setNotice({ type: "error", text: "Propvault couldn't reach the account service. Check your connection and try again." });
    } finally {
      setLoading(false);
    }
  }

  async function resendConfirmation() {
    const normalizedEmail = email.trim();
    if (!normalizedEmail) return;
    setResending(true);
    setNotice(null);
    try {
      const { error } = await supabase.auth.resend({
        type: "signup",
        email: normalizedEmail,
        options: { emailRedirectTo: confirmationCallbackUrl(window.location.origin, nextPath) },
      });
      if (error) {
        setNotice({ type: "error", text: signupErrorMessage(error.code) });
      } else {
        setNotice({ type: "success", text: `If ${normalizedEmail} can receive a confirmation message, a new link has been sent. Use the newest message; older links may have expired.` });
      }
    } catch {
      setNotice({ type: "error", text: "We couldn't request another confirmation email. Please try again shortly." });
    } finally {
      setResending(false);
    }
  }

  const loginPath = authPathWithNext("/auth/login", nextPath);

  return (
    <main className="relative isolate flex min-h-[calc(100svh-5rem)] overflow-hidden text-[#0b1f26]">
      <AccountBackdrop />

      {/* Left panel — desktop only */}
      <div className="relative hidden w-80 shrink-0 flex-col justify-between bg-[#1a3d2b] px-8 py-10 lg:flex">
        {/* Logo */}
        <div className="flex items-center gap-2.5">
          <svg className="h-7 w-7 text-[#f7f4ed]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.7} d="M3 9.75L12 3l9 6.75V21a.75.75 0 0 1-.75.75H15a.75.75 0 0 1-.75-.75v-4.5a.75.75 0 0 0-.75-.75h-3a.75.75 0 0 0-.75.75V21a.75.75 0 0 1-.75.75H3.75A.75.75 0 0 1 3 21V9.75Z" />
          </svg>
          <span className="font-display text-lg font-semibold text-[#f7f4ed]">PropVault</span>
        </div>

        {/* Heading */}
        <div>
          <h2 className="font-display text-3xl font-semibold leading-snug text-white">Join PropVault</h2>
          <p className="mt-3 text-sm leading-6 text-white/80">Be part of a transparent and trusted real estate community.</p>
        </div>

        {/* Decorative gradient cityscape */}
        <div className="pointer-events-none" aria-hidden="true">
          <div className="h-32 w-full rounded-xl bg-gradient-to-t from-[#0f2419] via-[#1a3d2b]/60 to-transparent" />
          <div className="mt-2 flex items-end gap-1.5 opacity-30">
            {[28, 48, 36, 56, 32, 44, 24, 40, 52, 30].map((h, i) => (
              <div key={i} className="flex-1 rounded-t bg-white/60" style={{ height: `${h}px` }} />
            ))}
          </div>
        </div>
      </div>

      {/* Right panel */}
      <div className="relative z-10 flex flex-1 items-center justify-center px-5 py-12 sm:px-8 sm:py-16">
        <section className="w-full max-w-xl rounded-2xl border border-white/70 bg-white/95 p-6 shadow-[0_20px_60px_rgba(11,31,38,0.2)] backdrop-blur-xl sm:p-10">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Create your account</p>
          <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">A good place to begin.</h1>
          <p className="mt-3 text-sm leading-6 text-[#58676a]">Your account lets you save your details and, if you choose, begin an agent profile. Public property browsing remains open to everyone.</p>

          <form onSubmit={handleSignup} className="mt-8 space-y-5">
            <label htmlFor="signup-name" className="block text-sm font-medium text-[#263c42]">Your name
              <input id="signup-name" name="name" type="text" autoComplete="name" required minLength={2} maxLength={120} value={fullName} onChange={(event) => setFullName(event.target.value)} className={inputClass} disabled={loading || resending} />
            </label>
            <label htmlFor="signup-email" className="block text-sm font-medium text-[#263c42]">Email address
              <input id="signup-email" name="email" type="email" autoComplete="email" required value={email} onChange={(event) => setEmail(event.target.value)} className={inputClass} disabled={loading || resending} />
            </label>
            <label htmlFor="signup-password" className="block text-sm font-medium text-[#263c42]">Password
              <input id="signup-password" name="password" type="password" autoComplete="new-password" required minLength={6} value={password} onChange={(event) => setPassword(event.target.value)} className={inputClass} disabled={loading || resending} />
              <span className="mt-1 block text-xs font-normal text-[#68777a]">Use at least 6 characters. Supabase may require more, depending on project settings.</span>
            </label>

            {/* Terms checkbox */}
            <label className="flex cursor-pointer items-start gap-3 text-sm text-[#263c42]">
              <input
                type="checkbox"
                required
                checked={agreedToTerms}
                onChange={(e) => setAgreedToTerms(e.target.checked)}
                disabled={loading || resending}
                className="mt-0.5 h-4 w-4 shrink-0 rounded border-[#d9d4c9] accent-[#1a3d2b]"
              />
              <span className="leading-5">I agree to the <Link href="/terms" className="font-semibold text-[#365c49] underline underline-offset-4">Terms of Service</Link> and <Link href="/privacy" className="font-semibold text-[#365c49] underline underline-offset-4">Privacy Policy</Link></span>
            </label>

            <button type="submit" disabled={loading || resending} className="inline-flex min-h-12 w-full items-center justify-center rounded-lg bg-[#1a3d2b] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#153324] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">
              {loading ? "Creating your account…" : "Create account"}
            </button>
          </form>

          {/* "or continue with" divider */}
          <div className="mt-5 flex items-center gap-3">
            <div className="flex-1 border-t border-[#ece8df]" />
            <span className="text-xs text-[#748084]">or continue with</span>
            <div className="flex-1 border-t border-[#ece8df]" />
          </div>

          <div className="mt-4 flex gap-3">
            {/* Google button — non-functional */}
            <button
              type="button"
              disabled
              className="inline-flex flex-1 items-center justify-center gap-2 rounded-lg border border-[#d9d4c9] bg-white px-4 py-2.5 text-sm font-semibold text-[#263c42] opacity-60 cursor-not-allowed"
            >
              {/* Google logo SVG */}
              <svg className="h-4 w-4" viewBox="0 0 24 24" aria-hidden="true">
                <path d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" fill="#4285F4" />
                <path d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" fill="#34A853" />
                <path d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z" fill="#FBBC05" />
                <path d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z" fill="#EA4335" />
              </svg>
              Google
            </button>

            {/* Apple button — non-functional */}
            <button
              type="button"
              disabled
              className="inline-flex flex-1 items-center justify-center gap-2 rounded-lg border border-[#d9d4c9] bg-white px-4 py-2.5 text-sm font-semibold text-[#263c42] opacity-60 cursor-not-allowed"
            >
              {/* Apple logo SVG */}
              <svg className="h-4 w-4" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                <path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z" />
              </svg>
              Apple
            </button>
          </div>

          {notice && <div role={notice.type === "error" ? "alert" : "status"} aria-live="polite" className={`mt-5 rounded-xl border px-4 py-3 text-sm leading-6 ${notice.type === "error" ? "border-red-200 bg-red-50 text-red-800" : "border-[#c9d9c8] bg-[#f0f6ee] text-[#355640]"}`}>{notice.text}</div>}
          {notice?.type === "error" && notice.text.includes("account profile") && <Link href="/account/profile" className="mt-3 inline-flex min-h-10 items-center text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Complete your profile</Link>}
          {confirmationAvailable && <button type="button" onClick={resendConfirmation} disabled={resending || loading} className="mt-3 min-h-10 rounded-md text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:opacity-50">{resending ? "Requesting another email…" : "Send another confirmation email"}</button>}

          <p className="mt-7 border-t border-[#ece8df] pt-5 text-sm text-[#58676a]">Already have an account? <Link href={loginPath} className="font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Sign in</Link></p>
        </section>
      </div>
    </main>
  );
}
