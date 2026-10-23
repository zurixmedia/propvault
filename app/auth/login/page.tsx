import LoginForm from "@/app/components/auth/LoginForm";
import { safeInternalRedirect } from "@/lib/auth/redirects";

const confirmationMessages: Record<string, string> = {
  "confirmation-expired": "That confirmation link has expired. Sign in if you already confirmed your account, or create your account again to request a fresh link.",
  "confirmation-invalid": "That confirmation link is invalid or has already been used. Try signing in, or request a fresh link from account creation.",
  "profile-save-failed": "Your account is confirmed, but Propvault could not save your profile name. Sign in and complete your account profile.",
};

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ next?: string | string[]; auth?: string | string[] }> }) {
  const { next, auth } = await searchParams;
  const nextValue = Array.isArray(next) ? next[0] : next;
  const authValue = Array.isArray(auth) ? auth[0] : auth;
  return <LoginForm nextPath={safeInternalRedirect(nextValue)} initialNotice={authValue ? confirmationMessages[authValue] : undefined} />;
}
