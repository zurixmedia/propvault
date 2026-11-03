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
          <header className="sticky top-0 z-50 w-full px-3 pt-3 sm:px-6 sm:pt-4 lg:px-8">
            <nav
              aria-label="Primary navigation"
              className="mx-auto flex max-w-[1440px] items-center justify-between rounded-full border border-white/80 bg-white/90 px-5 py-2.5 shadow-[0_4px_24px_rgba(15,23,42,0.06)] backdrop-blur-md transition-all sm:px-7 sm:py-3"
            >
              {/* Brand Logo & Wordmark matching design reference */}
              <Link
                href="/"
                className="inline-flex items-center gap-2.5 rounded-full font-display text-2xl font-bold tracking-tight text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#E1C16E]"
              >
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[#E1C16E]/15 text-[#E1C16E]">
                  <svg
                    viewBox="0 0 24 24"
                    fill="none"
                    className="h-6 w-6"
                    stroke="#E1C16E"
                    strokeWidth="2.2"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    aria-hidden="true"
                  >
                    <path d="M3 10.5 12 3l9 7.5v10a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1v-10z" />
                  </svg>
                </span>
                <span className="font-display text-[22px] font-bold text-[#0b1f26]">PropVault</span>
              </Link>

              <NavbarMenu signedIn={Boolean(signedInUser)} listingPath={listingPath} />
            </nav>
          </header>
          );
}
