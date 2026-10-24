import Link from "next/link";
import { redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import AgentOnboardingForm from "@/app/components/agent/AgentOnboardingForm";
import AccountBackdrop from "@/app/components/auth/AccountBackdrop";
import { AgentDashboardAccessError, getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";

export default async function AgentOnboardingPage({ searchParams }: { searchParams: Promise<{ submitted?: string }> }) {
  const { submitted } = await searchParams;
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fagent%2Fonboarding");

  let access: Awaited<ReturnType<typeof getAgentDashboardAccess>> = null;
  let statusUnavailable = false;
  try {
    access = await getAgentDashboardAccess(supabase, user.id);
  } catch (error) {
    statusUnavailable = true;
    console.error("[agent-verification] onboarding status load failed", {
      code: error instanceof AgentDashboardAccessError ? error.code : "unknown",
      message: error instanceof Error ? error.message : "Unknown status lookup error",
    });
  }
  const { data: profile, error: profileError } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", user.id)
    .maybeSingle();
  if (profileError) throw new Error(`Could not load account profile: ${profileError.message}`);

  let application = null;
  if (access) {
    const { data, error } = await supabase
      .from("agent_verification_applications")
      .select("id, full_name, agency_name, jurisdiction, credential_name, credential_number, status, applicant_feedback, submitted_at")
      .eq("agent_id", access.agent.id)
      .order("application_number", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (error) throw new Error(`Could not load agent application: ${error.message}`);
    application = data;
  }

  const status = access?.latestVerificationStatus === "VERIFIED"
    ? "VERIFIED"
    : application?.status ?? access?.latestVerificationStatus ?? null;

  return (
    <main className="relative isolate min-h-[70vh] overflow-hidden px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <AccountBackdrop />
      <section className="relative z-10 mx-auto max-w-3xl rounded-2xl border border-white/70 bg-white/95 p-6 shadow-[0_20px_60px_rgba(11,31,38,0.2)] backdrop-blur-xl sm:p-10">
        <Link href="/account" className="inline-flex min-h-9 items-center text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">← Your account</Link>
        <p className="mt-7 text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent onboarding</p>

        {statusUnavailable ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">We can’t check your application status right now.</h1>
            <p role="alert" className="mt-4 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">The application system may not be installed on this site yet. No new application was submitted. Please contact Propvault support or try again later.</p>
          </>
        ) : !user.email_confirmed_at ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Confirm your email to continue.</h1>
            <p role="status" className="mt-4 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">Your account email must be confirmed before an agent application can be submitted. Use the confirmation message sent to your email, then return here.</p>
          </>
        ) : status === "VERIFIED" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your agent profile is approved.</h1>
            <p className="mt-3 text-sm leading-6 text-[#58676a]">Your verified agent access is available. Continue to the dashboard or start a draft listing.</p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Link href="/agent/dashboard" className="inline-flex min-h-12 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5]">Open dashboard</Link>
              <Link href="/agent/listings/new" className="inline-flex min-h-12 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44]">List a property</Link>
            </div>
          </>
        ) : status === "PENDING" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your application is awaiting review.</h1>
            {submitted === "1" && <p role="status" className="mt-4 rounded-xl border border-[#c9d9c8] bg-[#f0f6ee] px-4 py-3 text-sm leading-6 text-[#355640]">Your application is recorded and awaiting review.</p>}
            <p role="status" className="mt-4 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">Your application was submitted on {application?.submitted_at ? new Date(application.submitted_at).toLocaleDateString("en") : "an earlier date"}. Listing tools remain locked until an administrator approves your agent profile.</p>
            <p className="mt-4 text-sm leading-6 text-[#58676a]">You can browse published properties while you wait. This page displays the status currently recorded for your application.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49]">Browse properties</Link>
          </>
        ) : status === "CHANGES_REQUESTED" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">More information is needed.</h1>
            <p role="status" className="mt-4 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">{application?.applicant_feedback || "An administrator requested changes to your application."} Update your details and resubmit for review.</p>
            <AgentOnboardingForm initialFullName={profile?.full_name ?? ""} initialDisplayName={access?.agent.display_name ?? ""} initialApplication={application} />
          </>
        ) : status === "REJECTED" ? (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your application was not approved.</h1>
            <p role="status" className="mt-4 rounded-xl border border-[#f0d5cf] bg-[#fbefec] px-4 py-3 text-sm leading-6 text-[#80413d]">{application?.applicant_feedback || "An administrator recorded a rejection."} Rejected applications cannot be resubmitted through this prototype. Contact Propvault support for next steps.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49]">Browse properties</Link>
          </>
        ) : (
          <>
            <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Apply for agent verification.</h1>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-[#58676a]">Your agent profile and application details help an authorized Propvault administrator review your request. Credential information is private to you and reviewers. Providing it does not mean it has been independently verified. Verification does not publish a property.</p>
            <AgentOnboardingForm initialFullName={profile?.full_name ?? ""} initialDisplayName={access?.agent.display_name ?? ""} initialApplication={application} />
          </>
        )}
      </section>
      <Footer />
    </main>
  );
}
