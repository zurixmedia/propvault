import { redirect } from "next/navigation";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";

export default async function AccountPage() {
  const supabase = await createClient();

  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    redirect("/auth/login");
  }

  const { data: profile, error } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", user.id)
    .single();

  if (error) {
    throw new Error(`Failed to load profile: ${error.message}`);
  }

  const agentAccess = await getAgentDashboardAccess(supabase, user.id);

  return (
    <main className="mx-auto max-w-3xl px-6 py-20">
      <h1 className="font-display text-4xl">Your Account</h1>

      <div className="mt-8 space-y-4 rounded-lg border border-white/10 p-6">
        <div>
          <p className="text-sm opacity-60">Email</p>
          <p>{user.email}</p>
        </div>

        <div>
          <p className="text-sm opacity-60">Name</p>
          <p>{profile.full_name || "Not set"}</p>
        </div>
      </div>

      <div className="mt-6 rounded-lg border border-white/10 bg-white/[0.03] p-6">
        <h2 className="font-display text-xl font-semibold">Agent workspace</h2>
        <p className="mt-2 text-sm opacity-70">
          {agentAccess?.latestVerificationStatus === "VERIFIED"
            ? "Your agent dashboard is available."
            : "The dashboard is available to agent profiles with approved verification."}
        </p>
        <Link
          href="/agent/dashboard"
          className="mt-4 inline-flex min-h-10 items-center rounded-md border border-white/20 px-4 text-sm font-medium transition-colors hover:bg-white/10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--pv-gold)]"
        >
          Open agent dashboard
        </Link>
      </div>

      <form action="/auth/logout" method="post" className="mt-8">
        <button
          type="submit"
          className="rounded-md border border-white/20 px-4 py-2"
        >
          Sign out
        </button>
      </form>
    </main>
  );
}
