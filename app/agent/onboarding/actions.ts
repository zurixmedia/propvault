"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { AgentDashboardAccessError, getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { validateAgentApplication } from "@/lib/security/agent-verification";
import { getAgentSubmissionErrorMessage, isMissingAgentApplicationSchema } from "@/lib/security/agent-submission-errors";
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
    return { message: "Enter a public display name using 2 to 100 characters." };
  }

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fagent%2Fonboarding");
  if (!user.email_confirmed_at) {
    return { message: "Confirm your email address before submitting your agent application." };
  }

  let access: Awaited<ReturnType<typeof getAgentDashboardAccess>>;
  try {
    access = await getAgentDashboardAccess(supabase, user.id);
  } catch (error) {
    console.error("[agent-verification] status lookup failed", {
      code: error instanceof AgentDashboardAccessError ? error.code : "unknown",
      message: error instanceof Error ? error.message : "Unknown status lookup error",
    });
    if (error instanceof AgentDashboardAccessError && isMissingAgentApplicationSchema(error.code)) {
      return { message: getAgentSubmissionErrorMessage(error.code) };
    }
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

  const { error: submissionError } = await supabase.rpc("submit_agent_verification_application", {
    p_full_name: validated.fields.fullName,
    p_display_name: displayName,
    p_agency_name: validated.fields.agencyName,
    p_jurisdiction: validated.fields.jurisdiction,
    p_credential_name: validated.fields.credentialName,
    p_credential_number: validated.fields.credentialNumber,
  });

  if (submissionError) {
    const diagnosticMessage = [
      validated.fields.fullName,
      validated.fields.agencyName,
      validated.fields.jurisdiction,
      validated.fields.credentialName,
      validated.fields.credentialNumber,
      displayName,
    ].filter((part): part is string => Boolean(part)).reduce(
      (message, part) => message.split(part).join("[redacted]"),
      submissionError.message,
    );
    console.error("[agent-verification] application RPC failed", {
      rpc: "submit_agent_verification_application",
      code: submissionError.code ?? "unknown",
      message: diagnosticMessage,
    });

    if (submissionError.code === "23505") {
      let current: Awaited<ReturnType<typeof getAgentDashboardAccess>> = null;
      try {
        current = await getAgentDashboardAccess(supabase, user.id);
      } catch { /* Keep the database rejection below if the follow-up lookup fails. */ }
      if (current?.applicationStatus === "PENDING") redirect("/agent/onboarding");
    }
    return { message: getAgentSubmissionErrorMessage(submissionError.code) };
  }

  revalidatePath("/agent/onboarding");
  revalidatePath("/account");
  revalidatePath("/agent/dashboard");
  redirect("/agent/onboarding?submitted=1");
}
