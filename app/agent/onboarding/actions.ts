"use server";

import { redirect } from "next/navigation";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";

export type AgentOnboardingState = { error?: string };

export async function createAgentProfileAction(
  _previousState: AgentOnboardingState,
  formData: FormData,
): Promise<AgentOnboardingState> {
  const fullName = String(formData.get("full_name") ?? "").trim();
  const displayName = String(formData.get("display_name") ?? "").trim();

  if (fullName.length < 2 || fullName.length > 120) return { error: "Enter your account name using 2 to 120 characters." };
  if (displayName.length < 2 || displayName.length > 100) return { error: "Enter a public display name using 2 to 100 characters." };

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fagent%2Fonboarding");

  let existingAccess;
  try {
    existingAccess = await getAgentDashboardAccess(supabase, user.id);
  } catch {
    return { error: "We couldn't verify your current agent profile. Please try again." };
  }
  if (existingAccess?.latestVerificationStatus === "VERIFIED") redirect("/agent/listings/new");
  if (existingAccess) redirect("/agent/onboarding");

  const { data: savedProfile, error: profileError } = await supabase
    .from("profiles")
    .update({ full_name: fullName })
    .eq("id", user.id)
    .select("id")
    .maybeSingle();
  if (profileError || !savedProfile) return { error: "We couldn't save your account name. Check your connection and try again." };

  const { error: insertError } = await supabase
    .from("agent_profiles")
    .insert({ profile_id: user.id, display_name: displayName });
  if (insertError) {
    if (insertError.code === "23505") {
      let accessAfterRace: Awaited<ReturnType<typeof getAgentDashboardAccess>> = null;
      try {
        accessAfterRace = await getAgentDashboardAccess(supabase, user.id);
      } catch {
        return { error: "An agent profile already exists, but its status could not be loaded. Refresh and try again." };
      }
      if (accessAfterRace) redirect("/agent/onboarding");
    }
    return { error: "We couldn't create your agent profile. Please try again." };
  }

  redirect("/agent/onboarding?created=1");
}
