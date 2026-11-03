import { redirect } from "next/navigation";
import AgentShell from "@/app/components/agent/AgentShell";
import ListingWizardHeader from "@/app/components/agent/ListingWizardHeader";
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
    <AgentShell activePath="/agent/listings">
      <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
        <div className="mx-auto max-w-4xl px-5 pb-16 pt-8 sm:px-8 sm:pb-20 sm:pt-10">
          <header className="mb-8 border-b border-[#e7e2d8] pb-7 sm:mb-10 sm:pb-9">
            <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace · new listing</p>
            <h1 className="mt-3 font-display text-4xl font-semibold leading-tight tracking-tight text-[#172f35] sm:text-5xl">Create a New Listing</h1>
            <p className="mt-4 max-w-2xl text-sm leading-6 text-[#58676a] sm:text-base sm:leading-7">Add property details, photos and documents.</p>
          </header>

          <ListingWizardHeader currentStep={1} />

          <ListingEditorForm action={createListingDraftAction} mode="create" submitLabel="Next: Add Media →" />
        </div>
      </main>
    </AgentShell>
  );
}
