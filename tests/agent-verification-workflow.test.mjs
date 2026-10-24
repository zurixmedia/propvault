import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { validateAgentApplication } from "../lib/security/agent-verification.ts";
import { getAgentSubmissionErrorMessage, isMissingAgentApplicationSchema } from "../lib/security/agent-submission-errors.ts";

const migrationUrl = new URL("../supabase/migrations/0007_agent_verification_admin_review.sql", import.meta.url);

test("applicant fields are normalized and bounded without inventing a credential requirement", () => {
  const valid = validateAgentApplication({
    fullName: "  Sam Agent ",
    agencyName: "  " ,
    jurisdiction: " Lagos State ",
    credentialName: "",
    credentialNumber: "",
  });
  assert.deepEqual(valid.errors, {});
  assert.deepEqual(valid.fields, {
    fullName: "Sam Agent",
    agencyName: null,
    jurisdiction: "Lagos State",
    credentialName: null,
    credentialNumber: null,
  });
});

test("applicant validation requires jurisdiction and paired optional credential details", () => {
  const missingJurisdiction = validateAgentApplication({ fullName: "Sam Agent", agencyName: "", jurisdiction: " ", credentialName: "", credentialNumber: "" });
  assert.equal(missingJurisdiction.fields, null);
  assert.ok(missingJurisdiction.errors.jurisdiction);

  const partialCredential = validateAgentApplication({ fullName: "Sam Agent", agencyName: "", jurisdiction: "Lagos", credentialName: "Estate licence", credentialNumber: "" });
  assert.equal(partialCredential.fields, null);
  assert.ok(partialCredential.errors.credentialName);
  assert.ok(partialCredential.errors.credentialNumber);

  const tooLong = validateAgentApplication({ fullName: "S".repeat(121), agencyName: "", jurisdiction: "Lagos", credentialName: "", credentialNumber: "" });
  assert.equal(tooLong.fields, null);
  assert.ok(tooLong.errors.fullName);
});

test("database submission requires confirmed ownership and serializes duplicate pending submissions", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  assert.match(migration, /auth\.users u[\s\S]*email_confirmed_at is not null/);
  assert.match(migration, /where p\.id = applicant_id\s+for update/i);
  assert.match(migration, /insert into public\.agent_profiles \(profile_id, display_name\)[\s\S]*on conflict \(profile_id\) do update[\s\S]*returning id into target_agent_id/i);
  assert.match(migration, /p_display_name text/);
  assert.match(migration, /submit_agent_verification_application\(text, text, text, text, text, text\)/);
  assert.match(migration, /create unique index agent_verification_applications_one_pending_per_agent_idx[\s\S]*where status = 'PENDING'/);
  assert.match(migration, /latest_application_status = 'PENDING'[\s\S]*already awaiting review/);
  assert.match(migration, /insert into public\.agent_verifications \(agent_id, status, verified_at, verified_by, notes\)[\s\S]*'PENDING'/);
});

test("submission errors identify missing Stage 7 schema without exposing submitted details", async () => {
  const action = await readFile(new URL("../app/agent/onboarding/actions.ts", import.meta.url), "utf8");
  const errorMessages = await readFile(new URL("../lib/security/agent-submission-errors.ts", import.meta.url), "utf8");
  assert.equal(isMissingAgentApplicationSchema("PGRST202"), true);
  assert.equal(isMissingAgentApplicationSchema("PGRST205"), true);
  assert.equal(isMissingAgentApplicationSchema("42883"), true);
  assert.equal(isMissingAgentApplicationSchema("23505"), false);
  assert.match(getAgentSubmissionErrorMessage("PGRST202"), /system is not fully installed/);
  assert.equal(
    getAgentSubmissionErrorMessage("PGRST205"),
    "The application system is not fully installed yet. No application was submitted. Please contact Propvault support.",
  );
  assert.match(getAgentSubmissionErrorMessage("23505"), /pending application may already exist/);
  assert.match(errorMessages, /application system is not fully installed yet/);
  assert.match(action, /application RPC failed[\s\S]*code: submissionError\.code/);
  assert.match(action, /getAgentSubmissionErrorMessage\(submissionError\.code\)/);
  assert.match(action, /\[redacted\]/);
  assert.match(action, /submissionError\.message/);
  assert.doesNotMatch(action, /\.from\("agent_profiles"\)\s*\.(insert|update)/);
  assert.doesNotMatch(action, /\.from\("profiles"\)\s*\.update/);
  assert.match(action, /p_display_name: displayName/);
});

test("application status queries, submission RPC, and review RPCs share the public application table", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  const dashboard = await readFile(new URL("../lib/data/agent-dashboard.ts", import.meta.url), "utf8");
  const onboardingPage = await readFile(new URL("../app/agent/onboarding/page.tsx", import.meta.url), "utf8");

  assert.match(migration, /create table public\.agent_verification_applications\s*\(/i);
  assert.doesNotMatch(migration, /create table private\.agent_verification_applications\s*\(/i);
  assert.match(dashboard, /\.from\("agent_verification_applications"\)/);
  assert.match(onboardingPage, /\.from\("agent_verification_applications"\)/);
  assert.match(migration, /insert into public\.agent_verification_applications\s*\(/i);
  assert.match(migration, /from public\.agent_verification_applications/g);
  assert.match(migration, /update public\.agent_verification_applications/g);
  assert.match(migration, /alter table public\.agent_verification_applications enable row level security/i);
  assert.match(migration, /create policy "Agents can view their own verification applications"[\s\S]*private\.is_agent_owner/);
  assert.match(migration, /create table private\.agent_verification_decisions/);
  assert.match(migration, /reviewer_notes text/);
});

test("application states and review transitions keep rejection terminal and changes request resubmittable", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  assert.match(migration, /status in \('PENDING', 'CHANGES_REQUESTED', 'REJECTED', 'VERIFIED'\)/);
  assert.match(migration, /latest_application_status = 'CHANGES_REQUESTED'/);
  assert.match(migration, /latest_application_status = 'REJECTED'[\s\S]*Contact Propvault support/);
  assert.match(migration, /current_status <> 'PENDING'[\s\S]*Only pending applications can be reviewed/);
  assert.match(migration, /p_decision in \('REJECTED', 'CHANGES_REQUESTED'\)[\s\S]*normalized_feedback is null/);
  assert.match(migration, /if p_decision in \('VERIFIED', 'REJECTED'\)[\s\S]*insert into public\.agent_verifications/);
  assert.match(migration, /private\.agent_verification_decisions[\s\S]*append-only/i);
  assert.match(migration, /before update or delete on private\.agent_verification_decisions/);
});

test("admin membership is private, and review functions authorize the authenticated caller", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  assert.match(migration, /create table private\.propvault_admin_memberships/);
  assert.match(migration, /revoke all on table private\.propvault_admin_memberships from public, anon, authenticated, service_role/);
  assert.match(migration, /target_profile_id = \(select auth\.uid\(\)\)/);
  assert.match(migration, /not private\.is_propvault_admin\(reviewer_id\)/);
  assert.match(migration, /applicant_profile_id = reviewer_id[\s\S]*cannot review your own/);
  for (const fn of ["admin_list_pending_agent_applications", "admin_get_agent_application", "admin_review_agent_application"]) {
    assert.match(migration, new RegExp(`revoke all on function public\\.${fn}\\([^;]*from public, anon`));
    assert.match(migration, new RegExp(`grant execute on function public\\.${fn}\\([^;]*to authenticated`));
  }
});

test("applicant credentials and reviewer notes are separated from public and applicant reads", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  assert.match(migration, /revoke all on table public\.agent_profiles from anon, authenticated/);
  assert.match(migration, /grant select \(id, display_name, avatar_url, bio, specializations, years_experience, deal_count, rating\)[\s\S]*to anon/);
  assert.doesNotMatch(migration, /grant select \([^)]*license_number[^)]*\)[\s\S]*to anon/i);
  assert.match(migration, /create policy "Agents can view their own verification applications"[\s\S]*private\.is_agent_owner/);
  assert.match(migration, /private\.agent_verification_decisions[\s\S]*reviewer_notes text/);
  assert.match(migration, /admin_get_agent_application[\s\S]*'reviewer_notes', d\.reviewer_notes/);
});

test("Stage 7 depends on ordered Stage 5 and 6, and listing authorization stays separate", async () => {
  const migration = await readFile(migrationUrl, "utf8");
  const listingActions = await readFile(new URL("../app/agent/listings/actions.ts", import.meta.url), "utf8");
  const propertyPolicy = await readFile(new URL("../supabase/migrations/0006_verified_agent_property_writes.sql", import.meta.url), "utf8");
  assert.match(migration, /property_media_cleanup_queue/);
  assert.match(migration, /requires all verified-agent property write policies from 0006/);
  assert.match(listingActions, /latestVerificationStatus !== "VERIFIED"/);
  assert.match(listingActions, /status: "DRAFT"/);
  assert.match(propertyPolicy, /private\.is_verified_agent\(agent_id\)/);
  assert.match(propertyPolicy, /status = 'DRAFT'/);
  for (const table of [
    "property_disclosures", "structural_reports", "property_issues",
    "builder_records", "occupancy_records", "rental_details",
  ]) {
    assert.match(migration, new RegExp(`on public\\.${table}[\\s\\S]*?private\\.is_verified_agent\\(`));
  }
  assert.match(migration, /related-table write policies are missing or changed/);
  assert.match(migration, /Unrecognized client-facing write policy/);
  assert.doesNotMatch(migration, /update public\.properties[\s\S]*status\s*=\s*'PUBLISHED'/i);
});

test("server actions require confirmed applicants and delegate review authorization to database RPCs", async () => {
  const applicantAction = await readFile(new URL("../app/agent/onboarding/actions.ts", import.meta.url), "utf8");
  const reviewerAction = await readFile(new URL("../app/admin/agents/actions.ts", import.meta.url), "utf8");
  const detailPage = await readFile(new URL("../app/admin/agents/[applicationId]/page.tsx", import.meta.url), "utf8");
  assert.match(applicantAction, /auth\.getUser\(\)/);
  assert.match(applicantAction, /user\.email_confirmed_at/);
  assert.match(applicantAction, /rpc\("submit_agent_verification_application"/);
  assert.match(reviewerAction, /auth\.getUser\(\)/);
  assert.match(reviewerAction, /rpc\("admin_review_agent_application"/);
  assert.match(detailPage, /rpc\("admin_get_agent_application"/);
  assert.match(detailPage, /application\.status === "PENDING"/);
});

test("admin pages use protected RPCs and expose no service-role client", async () => {
  const listPage = await readFile(new URL("../app/admin/agents/page.tsx", import.meta.url), "utf8");
  const detailPage = await readFile(new URL("../app/admin/agents/[applicationId]/page.tsx", import.meta.url), "utf8");
  const adminData = await readFile(new URL("../lib/data/admin.ts", import.meta.url), "utf8");
  assert.match(listPage, /isCurrentUserPropvaultAdmin\(supabase\)/);
  assert.match(detailPage, /isCurrentUserPropvaultAdmin\(supabase\)/);
  assert.match(adminData, /rpc\("is_current_user_propvault_admin"\)/);
  assert.doesNotMatch(`${listPage}${detailPage}${adminData}`, /SUPABASE_SERVICE_ROLE_KEY/);
});
