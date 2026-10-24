import Link from "next/link";
import { redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import AgentOnboardingForm from "@/app/components/agent/AgentOnboardingForm";
import AccountBackdrop from "@/app/components/auth/AccountBackdrop";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";

export default async function AgentOnboardingPage({ searchParams }: { searchParams: Promise<{ created?: string }> }) {
  const { created } = await searchParams;
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fagent%2Fonboarding");

  const access = await getAgentDashboardAccess(supabase, user.id);
  const { data: profile, error: profileError } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", user.id)
    .maybeSingle();
  if (profileError) throw new Error(`Could not load account profile: ${profileError.message}`);

  const status = access?.latestVerificationStatus ?? null;

  return (
    <main className="relative isolate min-h-[70vh] overflow-hidden px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <AccountBackdrop />
      <section className="relative z-10 mx-auto max-w-3xl rounded-2xl border border-white/70 bg-white/95 p-6 shadow-[0_20px_60px_rgba(11,31,38,0.2)] backdrop-blur-xl sm:p-10">
        <Link href="/account" className="inline-flex min-h-9 items-center text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">← Your account</Link>
        <p className="mt-7 text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent onboarding</p>

        {!access ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Start with your profile.</h1>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-[#58676a]">Create an agent profile to begin the listing journey. This does not approve the profile, verify credentials, or unlock listing tools. A Propvault administrator controls verification.</p>
            <AgentOnboardingForm initialFullName={profile?.full_name ?? ""} />
          </>
        ) : status === "VERIFIED" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your agent profile is approved.</h1>
            <p className="mt-3 text-sm leading-6 text-[#58676a]">Your verified agent access is available. Continue to the dashboard or start a draft listing.</p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Link href="/agent/dashboard" className="inline-flex min-h-12 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Open dashboard</Link>
              <Link href="/agent/listings/new" className="inline-flex min-h-12 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">List a property</Link>
            </div>
          </>
        ) : status === "PENDING" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your profile is awaiting verification.</h1>
            <p role="status" className="mt-4 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">A verification record is marked pending. Listing tools remain locked until an administrator records an approved status.</p>
            <p className="mt-4 text-sm leading-6 text-[#58676a]">You can browse published properties while you wait. This page will reflect the latest status when refreshed.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
          </>
        ) : status === "REJECTED" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Verification was not approved.</h1>
            <p role="status" className="mt-4 rounded-xl border border-[#f0d5cf] bg-[#fbefec] px-4 py-3 text-sm leading-6 text-[#80413d]">An administrator has recorded a rejected status. The current product has no resubmission workflow; contact your Propvault administrator for next steps.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
          </>
        ) : (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your profile is saved; verification is not recorded.</h1>
            {created === "1" && <p role="status" className="mt-4 rounded-xl border border-[#c9d9c8] bg-[#f0f6ee] px-4 py-3 text-sm leading-6 text-[#355640]">Your agent profile was created. It is not verified yet.</p>}
            <p className="mt-4 text-sm leading-6 text-[#58676a]">The database has no verification record for this profile. This app does not provide a verification submission or review workflow, so it cannot mark you pending or approved. Contact a Propvault administrator to request review. Listing tools stay unavailable until the administrator records verification.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
          </>
        )}
      </section>
      <Footer />
    </main>
  );
}
