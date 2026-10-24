# Stage 7 agent verification and administrator review

This workflow is implemented in `0007_agent_verification_admin_review.sql` and the Next.js application. The migration has not been applied to any Supabase project from this workspace. No live migration history, policies, users, or application records have been inspected.

## Migration order and preflight

Run migrations only through the normal ordered migration process in an isolated development project first. Stage 7 explicitly stops unless Stage 6's cleanup table exists and all three verified-agent property write policies from `0006` are present. A failed preflight in `0005` must be investigated and reconciled on its own; do not skip it, bypass unknown-policy checks, or apply `0006`/`0007` out of sequence. Existing local files and migration history do not prove the deployed project's state.

The migration does not alter property publication or disclosure policies. It uses the existing `agent_verifications` table as the authorization ledger checked by `private.is_verified_agent`; only the review RPC can append an approval or rejection. A change request remains unverified. Each decision is recorded in private append-only history with a separate applicant-facing reason and reviewer-only notes.

The application table keeps credential details out of the public directory and is readable only by its applicant through RLS. Public agent-profile grants are narrowed so the legacy `license_number` column cannot be read or written by browser roles. Existing legacy licence values are not copied, deleted, or rewritten; inspect and reconcile them as a database owner before migration if reviewers need those records.

The current prototype policy allows resubmission only after `CHANGES_REQUESTED`. Rejection is terminal and directs the applicant to Propvault support. Decide whether that is the intended product policy before launch. Account deletion is restricted while an application or administrator membership references the profile, so establish a retention/deletion process before collecting real credential data.

## Provision the first administrator

There is no signup route or client-side operation that can create administrator membership. Provision the initial reviewer manually as the Supabase project owner after the person has an account and has confirmed their email:

1. In the intended project's Auth user list, locate the reviewer by email and copy that user's Auth UID. Confirm the identity out of band; do not accept a UID from the person being promoted.
2. In the Supabase SQL Editor, connected to that same project with owner privileges, run the following after migration `0007` is applied, replacing the placeholder with the confirmed Auth UID:

   ```sql
   insert into private.propvault_admin_memberships (profile_id)
   values ('00000000-0000-0000-0000-000000000000'::uuid);
   ```

3. Confirm exactly one row was added using the same owner-controlled SQL session. Do not expose the table through PostgREST or grant its privileges to application roles.
4. To remove access, the project owner deletes that exact membership row. Review functions check membership in PostgreSQL on each call, so a revoked reviewer cannot rely on a stale UI session.

The SQL Editor operation is deliberately not an application action or migration seed. Never insert the current applicant's UID based on a request parameter, profile metadata, or client-supplied value.

## Isolated development checks

After reviewing the SQL, test it only in a disposable development project with representative existing rows and policies. Confirm preflight behavior before applying it. Then test:

- anonymous and ordinary authenticated calls to each `admin_*` RPC are denied;
- an authenticated applicant can submit only for their own profile after email confirmation, and concurrent duplicate submissions leave one pending application;
- applicant reads cannot return credential data belonging to another user or reviewer-only notes;
- only a project-owner-provisioned reviewer can see pending records and execute decisions;
- a reviewer cannot decide their own application, and stale/non-pending decisions are rejected;
- approval appends `VERIFIED` to `agent_verifications`, rejection appends `REJECTED`, and a change request leaves the agent unverified;
- only a change-requested application can be resubmitted; a rejection remains terminal;
- unverified agents cannot create property drafts under the `0006` policy, while verified agents can create only drafts;
- approving an agent does not change any property status or disclosure status;
- existing Stage 6 Storage policies, buckets, private evidence reads, and recovery paths continue to pass their separate review.

The repository tests are local unit/static checks only. They do not prove database function permissions, RLS, migrations, Auth confirmation claims, or live application behavior.
