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
    <main className="relative isolate flex min-h-[calc(100svh-5rem)] items-center justify-center overflow-hidden px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <AccountBackdrop />
      <section className="relative z-10 mx-auto w-full max-w-xl rounded-2xl border border-white/70 bg-white/95 p-6 shadow-[0_20px_60px_rgba(11,31,38,0.2)] backdrop-blur-xl sm:p-10">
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
          <button type="submit" disabled={loading || resending} className="inline-flex min-h-12 w-full items-center justify-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">
            {loading ? "Creating your account…" : "Create account"}
          </button>
        </form>

        {notice && <div role={notice.type === "error" ? "alert" : "status"} aria-live="polite" className={`mt-5 rounded-xl border px-4 py-3 text-sm leading-6 ${notice.type === "error" ? "border-red-200 bg-red-50 text-red-800" : "border-[#c9d9c8] bg-[#f0f6ee] text-[#355640]"}`}>{notice.text}</div>}
        {notice?.type === "error" && notice.text.includes("account profile") && <Link href="/account/profile" className="mt-3 inline-flex min-h-10 items-center text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Complete your profile</Link>}
        {confirmationAvailable && <button type="button" onClick={resendConfirmation} disabled={resending || loading} className="mt-3 min-h-10 rounded-md text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:opacity-50">{resending ? "Requesting another email…" : "Send another confirmation email"}</button>}

        <p className="mt-7 border-t border-[#ece8df] pt-5 text-sm text-[#58676a]">Already have an account? <Link href={loginPath} className="font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Sign in</Link></p>
      </section>
    </main>
  );
}
