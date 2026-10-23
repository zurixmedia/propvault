import SignupForm from "@/app/components/auth/SignupForm";
import { safeInternalRedirect } from "@/lib/auth/redirects";

export default async function SignupPage({ searchParams }: { searchParams: Promise<{ next?: string | string[] }> }) {
  const { next } = await searchParams;
  const nextValue = Array.isArray(next) ? next[0] : next;
  return <SignupForm nextPath={safeInternalRedirect(nextValue)} />;
}
