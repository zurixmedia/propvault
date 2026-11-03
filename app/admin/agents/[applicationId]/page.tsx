import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import { reviewAgentApplicationAction } from "@/app/admin/agents/actions";
import { isCurrentUserPropvaultAdmin } from "@/lib/data/admin";
import { createClient } from "@/lib/supabase/server";

type ReviewHistoryItem = {
  id: string;
  from_status: string | null;
  to_status: string;
  applicant_feedback: string | null;
  reviewer_notes: string | null;
  actor_profile_id: string | null;
  actor_type: "APPLICANT" | "ADMIN";
  created_at: string;
};

type ApplicationDetails = {
  application: {
    id: string;
    agent_id: string;
    full_name: string;
    agency_name: string | null;
    jurisdiction: string;
    credential_name: string | null;
    credential_number: string | null;
    status: "PENDING" | "CHANGES_REQUESTED" | "REJECTED" | "VERIFIED";
    applicant_feedback: string | null;
    submitted_at: string;
    reviewed_at: string | null;
  };
  history: ReviewHistoryItem[];
};

const fieldClass = "mt-2 min-h-11 w-full rounded-lg border border-[#d9d4c9] bg-white px-3 text-sm text-[#172f35] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]";

function getInitials(name: string): string {
  return name
    .split(" ")
    .filter(Boolean)
    .slice(0, 2)
    .map((n) => n[0].toUpperCase())
    .join("");
}

export default async function AdminAgentApplicationDetailPage({
  params,
  searchParams,
}: {
  params: Promise<{ applicationId: string }>;
  searchParams: Promise<{ error?: string; reviewed?: string }>;
}) {
  const { applicationId } = await params;
  const query = await searchParams;
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(applicationId)) notFound();

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect(`/auth/login?next=${encodeURIComponent(`/admin/agents/${applicationId}`)}`);
  let isAdmin = false;
  let adminCheckFailed = false;
  try {
    isAdmin = await isCurrentUserPropvaultAdmin(supabase);
  } catch {
    adminCheckFailed = true;
  }
  if (adminCheckFailed) return <ReviewerMessage message="Administrator access could not be checked. Try again later." />;
  if (!isAdmin) return <ReviewerMessage message="This page is available to authorized Propvault reviewers only." />;

  const { data, error } = await supabase.rpc("admin_get_agent_application", { p_application_id: applicationId });
  if (error) return <ReviewerMessage message="The application could not be loaded. No review decision was changed." />;
  if (!data) notFound();
  const details = data as unknown as ApplicationDetails;
  const { application, history } = details;

  const errorMessages: Record<string, string> = {
    invalid: "The application link was invalid.",
    decision: "Choose a valid review decision.",
    reason: "A reason is required for rejection or a change request.",
    length: "One or more notes exceed the allowed length.",
    denied: "The database did not authorize this review action.",
    stale: "This application is no longer pending. Refresh to see its current state.",
    save: "The review decision could not be saved.",
  };

  const initials = getInitials(application.full_name);

  return (
    <main className="min-h-[70vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <section className="mx-auto max-w-4xl">
        <Link href="/admin/agents" className="text-sm font-semibold text-[#365c49] underline underline-offset-4">← Pending applications</Link>

        <div className="mt-7">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent Verification Queue</p>
          <h1 className="mt-1 font-display text-3xl font-semibold tracking-tight text-[#172f35]">Review agent applications and take action.</h1>
        </div>

        {/* Applicant card */}
        <div className="mt-7 rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_4px_16px_rgba(11,31,38,0.04)] sm:p-7">
          <div className="flex flex-wrap items-center gap-4">
            {/* Avatar */}
            <div className="flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-[#e8eae9] text-lg font-bold text-[#4f5e61]" aria-hidden="true">
              {initials}
            </div>
            <div className="min-w-0 flex-1">
              <div className="flex flex-wrap items-center gap-3">
                <h2 className="font-display text-xl font-semibold text-[#172f35]">{application.full_name}</h2>
                <span className="rounded-full bg-[#fff2c7] px-3 py-1 text-xs font-semibold text-[#725810]">
                  {application.status === "PENDING" ? "Pending" : application.status.replaceAll("_", " ")}
                </span>
              </div>
              <p className="mt-1 text-sm text-[#58676a]">
                {application.agency_name || "Independent agent"} · {application.jurisdiction}
              </p>
              <p className="mt-0.5 text-xs text-[#748084]">
                Submitted {new Date(application.submitted_at).toLocaleString("en")}
              </p>
            </div>
          </div>

          {/* Submitted information */}
          <div className="mt-6 border-t border-[#efede7] pt-5">
            <h3 className="text-sm font-semibold text-[#263c42]">Submitted Information</h3>
            <ul className="mt-3 space-y-2">
              {[
                "Profile Details",
                "Business Information",
                "Supporting Documents",
              ].map((item) => (
                <li key={item} className="flex items-center gap-2.5 text-sm text-[#526165]">
                  <svg className="h-4 w-4 shrink-0 text-[#2f7d5b]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.5} d="M5 13l4 4L19 7" />
                  </svg>
                  {item}
                </li>
              ))}
            </ul>
          </div>

          {/* Application details */}
          <dl className="mt-6 grid gap-4 border-t border-[#efede7] pt-5 sm:grid-cols-2">
            <div><dt className="text-xs font-semibold uppercase tracking-wider text-[#748084]">Credential provided</dt><dd className="mt-1 text-sm text-[#263c42]">{application.credential_name || "None provided"}</dd></div>
            {application.credential_number && <div><dt className="text-xs font-semibold uppercase tracking-wider text-[#748084]">Credential number</dt><dd className="mt-1 break-all font-mono text-sm text-[#263c42]">{application.credential_number}</dd></div>}
            {application.applicant_feedback && <div className="sm:col-span-2"><dt className="text-xs font-semibold uppercase tracking-wider text-[#748084]">Latest applicant-facing feedback</dt><dd className="mt-1 whitespace-pre-wrap text-sm leading-6 text-[#263c42]">{application.applicant_feedback}</dd></div>}
          </dl>
        </div>

        {query.reviewed === "1" && <p role="status" className="mt-5 rounded-xl border border-[#c9d9c8] bg-[#f0f6ee] px-4 py-3 text-sm text-[#355640]">The review decision was recorded.</p>}
        {query.error && <p role="alert" className="mt-5 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-800">{errorMessages[query.error] ?? "The review action could not be completed."}</p>}

        {application.status === "PENDING" ? (
          <form action={reviewAgentApplicationAction} className="mt-7 space-y-5 rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-7">
            <input type="hidden" name="application_id" value={application.id} />
            <label htmlFor="review-decision" className="block text-sm font-semibold text-[#263c42]">Decision
              <select id="review-decision" name="decision" required className={fieldClass} defaultValue="">
                <option value="" disabled>Choose a decision</option>
                <option value="VERIFIED">Approve agent verification</option>
                <option value="CHANGES_REQUESTED">Request changes</option>
                <option value="REJECTED">Reject application</option>
              </select>
            </label>
            <label htmlFor="applicant-feedback" className="block text-sm font-semibold text-[#263c42]">Reason or message for applicant
              <textarea id="applicant-feedback" name="applicant_feedback" rows={4} maxLength={2000} className={fieldClass} placeholder="Required for a change request or rejection; optional for approval." />
            </label>
            <label htmlFor="reviewer-notes" className="block text-sm font-semibold text-[#263c42]">Private reviewer notes
              <textarea id="reviewer-notes" name="reviewer_notes" rows={3} maxLength={4000} className={fieldClass} placeholder="Visible only to authorized reviewers." />
            </label>
            <p className="text-xs leading-5 text-[#68777a]">Approving verifies this agent profile only. It does not publish any property or approve property disclosures.</p>

            {/* Action buttons */}
            <div className="flex flex-wrap gap-3 pt-1">
              <button type="submit" name="decision_override" value="VERIFIED" className="inline-flex min-h-11 items-center rounded-lg bg-[#1a3d2b] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#153324] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Approve</button>
              <button type="submit" name="decision_override" value="REJECTED" className="inline-flex min-h-11 items-center rounded-lg border border-red-300 bg-white px-5 text-sm font-semibold text-red-700 transition-colors hover:bg-red-50 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-red-400">Reject</button>
              <button type="submit" name="decision_override" value="CHANGES_REQUESTED" className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4ca] bg-white px-5 text-sm font-semibold text-[#4f5e61] transition-colors hover:bg-[#f5f3ef] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Request Changes</button>
            </div>
          </form>
        ) : (
          <p className="mt-6 rounded-xl border border-[#eadfbf] bg-[#fff8e6] p-4 text-sm text-[#665528]">This application is no longer pending, so it cannot be reviewed again.</p>
        )}

        <section aria-labelledby="history-heading" className="mt-9">
          <h2 id="history-heading" className="font-display text-2xl font-semibold text-[#172f35]">Decision history</h2>
          <ol className="mt-4 space-y-3">
            {history.map((item) => (
              <li key={item.id} className="rounded-xl border border-[#e4dfd5] bg-white p-4 sm:p-5">
                <div className="flex flex-wrap items-baseline justify-between gap-2">
                  <p className="text-sm font-semibold text-[#263c42]">{item.actor_type === "ADMIN" ? "Reviewer" : "Applicant"}: {item.to_status.replaceAll("_", " ")}</p>
                  <time className="text-xs text-[#748084]" dateTime={item.created_at}>{new Date(item.created_at).toLocaleString("en")}</time>
                </div>
                {item.applicant_feedback && <p className="mt-2 whitespace-pre-wrap text-sm leading-6 text-[#58676a]">Applicant message: {item.applicant_feedback}</p>}
                {item.reviewer_notes && <p className="mt-2 whitespace-pre-wrap text-sm leading-6 text-[#58676a]">Private reviewer notes: {item.reviewer_notes}</p>}
              </li>
            ))}
          </ol>
        </section>
      </section>
      <Footer />
    </main>
  );
}

function ReviewerMessage({ message }: { message: string }) {
  return (
    <main className="min-h-[70vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div className="mx-auto max-w-2xl rounded-2xl border border-[#e4dfd5] bg-white p-8 text-center">
        <h1 className="font-display text-2xl font-semibold text-[#172f35]">Agent application review</h1>
        <p role="status" className="mt-3 text-sm leading-6 text-[#58676a]">{message}</p>
        <Link href="/account" className="mt-5 inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-4 text-sm font-semibold text-[#365c49]">Return to account</Link>
      </div>
      <Footer />
    </main>
  );
}
