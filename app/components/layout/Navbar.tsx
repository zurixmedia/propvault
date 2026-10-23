import Link from "next/link";
import NavbarMenu from "@/app/components/layout/NavbarMenu";
import { authPathWithNext } from "@/lib/auth/redirects";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";

export default async function Navbar() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  const signedInUser = error ? null : user;
  let listingPath = authPathWithNext("/auth/signup", "/agent/onboarding");
  if (signedInUser) {
    listingPath = "/agent/onboarding";
    try {
      const access = await getAgentDashboardAccess(supabase, signedInUser.id);
      if (access?.latestVerificationStatus === "VERIFIED") listingPath = "/agent/listings/new";
    } catch {
      // The destination performs its own authorization and displays its own
      // data error. Keep the public navigation available during a lookup issue.
    }
  }

  return (
    <header className="border-b border-[#e6e1d7] bg-[#f7f5ef] text-[#0b1f26]">
      <nav aria-label="Primary navigation" className="mx-auto flex max-w-[1480px] flex-wrap items-center justify-between gap-x-6 gap-y-3 px-5 py-4 sm:px-8 lg:flex-nowrap lg:px-10">
        <Link href="/" className="inline-flex min-h-10 items-center gap-2 rounded-sm font-display text-2xl font-bold tracking-tight text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">
          <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" className="h-6 w-6" stroke="currentColor" strokeWidth="1.6"><path strokeLinecap="round" strokeLinejoin="round" d="m3.5 10 8.5-7 8.5 7v10a1 1 0 0 1-1 1h-5v-6h-5v6h-5a1 1 0 0 1-1-1V10Z" /></svg>
          Propvault
        </Link>

        <NavbarMenu signedIn={Boolean(signedInUser)} listingPath={listingPath} />
      </nav>
    </header>
  );
}
