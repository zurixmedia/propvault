"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { validateAgentApplication } from "@/lib/security/agent-verification";
import { createClient } from "@/lib/supabase/server";
import type { AgentApplicationErrors } from "@/lib/types/agent-verification";

export type AgentOnboardingState = { message?: string; fieldErrors?: AgentApplicationErrors };

function value(formData: FormData, key: string): string {
  const entry = formData.get(key);
  return typeof entry === "string" ? entry : "";
}

export async function createAgentProfileAction(
  _previousState: AgentOnboardingState,
  formData: FormData,
): Promise<AgentOnboardingState> {
  const validated = validateAgentApplication({
    fullName: value(formData, "full_name"),
    agencyName: value(formData, "agency_name"),
    jurisdiction: value(formData, "jurisdiction"),
    credentialName: value(formData, "credential_name"),
    credentialNumber: value(formData, "credential_number"),
  });
  const displayName = value(formData, "display_name").trim();
  if (!validated.fields) return { message: "Review the application fields and try again.", fieldErrors: validated.errors };
  if (displayName.length < 2 || displayName.length > 100) {
    return { message: "Enter a public display name using 2 to 100 characters.", fieldErrors: { fullName: "Check your application details before submitting." } };
  }

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fagent%2Fonboarding");
  if (!user.email_confirmed_at) {
    return { message: "Confirm your email address before submitting your agent application." };
  }

  let access;
  try {
    access = await getAgentDashboardAccess(supabase, user.id);
  } catch {
    return { message: "We couldn't verify your current agent status. Please try again." };
  }
  if (access?.latestVerificationStatus === "VERIFIED") redirect("/agent/listings/new");
  if (access?.applicationStatus === "PENDING") redirect("/agent/onboarding");
  if (access?.applicationStatus === "REJECTED" || access?.latestVerificationStatus === "REJECTED") {
    return { message: "This application was rejected. Contact Propvault support for next steps." };
  }
  if (access && !access.applicationStatus && access.latestVerificationStatus === "PENDING") {
    return { message: "A verification is already awaiting review. Refresh this page for its status." };
  }

  const { data: savedProfile, error: profileError } = await supabase
    .from("profiles")
    .update({ full_name: validated.fields.fullName })
    .eq("id", user.id)
    .select("id")
    .maybeSingle();
  if (profileError || !savedProfile) return { message: "We couldn't save your account name. Check your connection and try again." };

  if (!access) {
    const { error: createAgentError } = await supabase
      .from("agent_profiles")
      .insert({ profile_id: user.id, display_name: displayName });
    if (createAgentError && createAgentError.code !== "23505") {
      return { message: "We couldn't create your agent profile. Please try again." };
    }
  } else {
    const { error: updateAgentError } = await supabase
      .from("agent_profiles")
      .update({ display_name: displayName })
      .eq("id", access.agent.id)
      .eq("profile_id", user.id);
    if (updateAgentError) return { message: "We couldn't save your agent display name. Please try again." };
  }

  const { error: submissionError } = await supabase.rpc("submit_agent_verification_application", {
    p_full_name: validated.fields.fullName,
    p_agency_name: validated.fields.agencyName,
    p_jurisdiction: validated.fields.jurisdiction,
    p_credential_name: validated.fields.credentialName,
    p_credential_number: validated.fields.credentialNumber,
  });

  if (submissionError) {
    if (submissionError.code === "23505") {
      let current: Awaited<ReturnType<typeof getAgentDashboardAccess>> = null;
      try {
        current = await getAgentDashboardAccess(supabase, user.id);
      } catch { /* Keep the database rejection below if the follow-up lookup fails. */ }
      if (current?.applicationStatus === "PENDING") redirect("/agent/onboarding");
    }
    return { message: "Your application was not submitted. No success was recorded. Please review the form and try again." };
  }

  revalidatePath("/agent/onboarding");
  revalidatePath("/account");
  revalidatePath("/agent/dashboard");
  redirect("/agent/onboarding?submitted=1");
}
