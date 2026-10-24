"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export async function reviewAgentApplicationAction(formData: FormData): Promise<void> {
  const applicationId = String(formData.get("application_id") ?? "");
  const decision = String(formData.get("decision") ?? "");
  const applicantFeedback = String(formData.get("applicant_feedback") ?? "").trim();
  const reviewerNotes = String(formData.get("reviewer_notes") ?? "").trim();

  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(applicationId)) {
    redirect("/admin/agents?error=invalid");
  }
  if (!["VERIFIED", "REJECTED", "CHANGES_REQUESTED"].includes(decision)) {
    redirect(`/admin/agents/${applicationId}?error=decision`);
  }
  if ((decision === "REJECTED" || decision === "CHANGES_REQUESTED") && (applicantFeedback.length < 2 || applicantFeedback.length > 2000)) {
    redirect(`/admin/agents/${applicationId}?error=reason`);
  }
  if (applicantFeedback.length > 2000 || reviewerNotes.length > 4000) {
    redirect(`/admin/agents/${applicationId}?error=length`);
  }

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect(`/auth/login?next=${encodeURIComponent(`/admin/agents/${applicationId}`)}`);

  const { error } = await supabase.rpc("admin_review_agent_application", {
    p_application_id: applicationId,
    p_decision: decision,
    p_applicant_feedback: applicantFeedback || null,
    p_reviewer_notes: reviewerNotes || null,
  });
  if (error) {
    const reason = error.code === "42501" ? "denied" : error.code === "55000" ? "stale" : "save";
    redirect(`/admin/agents/${applicationId}?error=${reason}`);
  }

  revalidatePath("/admin/agents");
  revalidatePath(`/admin/agents/${applicationId}`);
  revalidatePath("/agent/onboarding");
  revalidatePath("/account");
  revalidatePath("/agent/dashboard");
  redirect(`/admin/agents/${applicationId}?reviewed=1`);
}
