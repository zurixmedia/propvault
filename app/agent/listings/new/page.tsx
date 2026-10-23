import Link from "next/link";
import { redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import ListingEditorForm from "@/app/components/agent/ListingEditorForm";
import { createListingDraftAction } from "@/app/agent/listings/actions";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";
import { authPathWithNext } from "@/lib/auth/redirects";

export default async function NewAgentListingPage() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect(authPathWithNext("/auth/login", "/agent/listings/new"));

  const access = await getAgentDashboardAccess(supabase, user.id);
  if (!access || access.latestVerificationStatus !== "VERIFIED") redirect("/agent/dashboard");

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <div className="mx-auto max-w-4xl px-5 pb-16 pt-8 sm:px-8 sm:pb-20 sm:pt-12">
        <Link href="/agent/dashboard" className="inline-flex min-h-10 items-center gap-2 text-sm font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"><span aria-hidden="true">←</span> Dashboard</Link>
        <header className="mb-8 mt-6 border-b border-[#e7e2d8] pb-7 sm:mb-10 sm:mt-8 sm:pb-9">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace · new listing</p>
          <h1 className="mt-3 font-display text-4xl font-semibold leading-tight tracking-tight text-[#172f35] sm:text-5xl">Give the property a clear start.</h1>
          <p className="mt-4 max-w-2xl text-sm leading-6 text-[#58676a] sm:text-base sm:leading-7">Create a private draft using the details you have confirmed. You can return to edit it from your dashboard.</p>
        </header>
        <ListingEditorForm action={createListingDraftAction} mode="create" />
      </div>
      <Footer />
    </main>
  );
}
