import { redirect } from "next/navigation";
import Link from "next/link";
import Footer from "@/app/components/layout/Footer";
import { getAgentApplicationDisplayStatus, getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { isCurrentUserPropvaultAdmin } from "@/lib/data/admin";
import { createClient } from "@/lib/supabase/server";

export default async function AccountPage({ searchParams }: { searchParams: Promise<{ profile?: string }> }) {
  const { profile: profileNotice } = await searchParams;
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Faccount");

  const { data: profile, error } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", user.id)
    .maybeSingle();
  if (error) throw new Error(`Failed to load profile: ${error.message}`);

  const agentAccess = await getAgentDashboardAccess(supabase, user.id);
  const status = getAgentApplicationDisplayStatus(agentAccess);
  let isAdmin = false;
  try {
    isAdmin = await isCurrentUserPropvaultAdmin(supabase);
  } catch {
    // Admin navigation is an enhancement; protected review operations recheck in PostgreSQL.
  }

  return (
    <main className="min-h-[68vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div className="mx-auto max-w-3xl">
        <header>
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Your Propvault account</p>
          <h1 className="mt-3 font-display text-4xl font-semibold tracking-tight text-[#172f35]">Your account</h1>
          <p className="mt-3 text-sm leading-6 text-[#58676a]">Manage your account details and see where your agent access stands.</p>
        </header>

        {profileNotice === "saved" && <p role="status" className="mt-6 rounded-xl border border-[#c9d9c8] bg-[#f0f6ee] px-4 py-3 text-sm text-[#355640]">Your account name has been saved.</p>}

        <section aria-labelledby="account-details-heading" className="mt-7 rounded-2xl border border-[#e4dfd5] bg-white p-6 sm:p-8">
          <h2 id="account-details-heading" className="font-display text-2xl font-semibold text-[#172f35]">Account details</h2>
          <dl className="mt-5 grid gap-5 sm:grid-cols-2">
            <div>
              <dt className="text-xs font-semibold uppercase tracking-[0.12em] text-[#748084]">Email</dt>
              <dd className="mt-1 break-all text-sm text-[#263c42]">{user.email ?? "Email not available"}</dd>
            </div>
            <div>
              <dt className="text-xs font-semibold uppercase tracking-[0.12em] text-[#748084]">Name</dt>
              <dd className="mt-1 text-sm text-[#263c42]">{profile?.full_name || "Not set"}</dd>
            </div>
          </dl>
          <Link href="/account/profile" className="mt-6 inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-4 text-sm font-semibold text-[#365c49] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Edit account name</Link>
        </section>

        <section aria-labelledby="agent-status-heading" className="mt-5 rounded-2xl border border-[#e4dfd5] bg-white p-6 sm:p-8">
          <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#806316]">Agent workspace</p>
          <h2 id="agent-status-heading" className="mt-2 font-display text-2xl font-semibold text-[#172f35]">{!agentAccess ? "Begin an agent profile" : status === "VERIFIED" ? "Agent access approved" : status === "PENDING" ? "Verification pending" : status === "CHANGES_REQUESTED" ? "Application changes requested" : status === "REJECTED" ? "Verification not approved" : "Application not submitted"}</h2>
          <p className="mt-3 text-sm leading-6 text-[#58676a]">
            {!agentAccess
              ? "Create an agent profile to begin. Profile creation does not verify identity or unlock listing tools."
              : status === "VERIFIED"
                ? "Your account has an approved verification record. Your dashboard and draft listing tools are available."
                : status === "PENDING"
                  ? "An administrator has recorded a pending verification. Listing tools remain unavailable until approval."
              : status === "CHANGES_REQUESTED"
                    ? agentAccess.applicantFeedback || "An administrator requested changes. Update your application before resubmitting."
                    : status === "REJECTED"
                      ? agentAccess.applicantFeedback || "An administrator recorded a rejection. Contact Propvault support for next steps."
                      : status === "PENDING"
                        ? "Your application is awaiting administrator review. Listing tools remain unavailable until approval."
                        : "Your profile exists, but no verification application has been submitted."}
          </p>
          <Link href={status === "VERIFIED" ? "/agent/dashboard" : "/agent/onboarding"} className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">{status === "VERIFIED" ? "Open agent dashboard" : agentAccess ? "View application status" : "Start agent application"}</Link>
        </section>

        <div className="mt-7 flex flex-wrap items-center gap-4">
          <Link href="/properties" className="text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
          {isAdmin && <Link href="/admin/agents" className="text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Review agent applications</Link>}
          <form action="/auth/logout" method="post">
            <button type="submit" className="inline-flex min-h-10 items-center rounded-lg px-3 text-sm font-semibold text-[#58676a] transition-colors hover:bg-[#efede7] hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Sign out</button>
          </form>
        </div>
      </div>
      <Footer />
    </main>
  );
}
