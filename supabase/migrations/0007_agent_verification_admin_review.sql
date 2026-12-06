-- Apply this migration only after 0005 and 0006 succeed in the normal order.
-- It does not change listing publication rules or grant direct reviewer writes.
begin;
do $$
declare
  guarded_policy_count integer;
  existing_policy record;
  related_write_policy_count integer;
begin
  if to_regclass('public.property_media_cleanup_queue') is null
    or to_regclass('public.agent_verifications') is null then
    raise exception 'Stage 7 requires the Stage 6 and base agent-verification schema. Apply and review migrations in order.';
  end if;

  select count(*) into guarded_policy_count
  from pg_policies
  where schemaname = 'public'
    and tablename = 'properties'
    and policyname in (
      'Agents can create draft properties',
      'Agents can update their own properties',
      'Agents can delete non-published properties'
    )
    and cmd in ('INSERT', 'UPDATE', 'DELETE')
    and (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ilike '%is_verified_agent%';

  if guarded_policy_count <> 3 then
    raise exception 'Stage 7 requires all verified-agent property write policies from 0006. Do not skip or reorder migrations.';
  end if;

  -- These Stage 3 policies also mutate listing data. Validate every expected
  -- policy and stop if an unknown client-facing write policy needs review.
  select count(*) into related_write_policy_count
  from pg_policies
  where schemaname = 'public'
    and tablename in (
      'property_disclosures', 'structural_reports', 'property_issues',
      'builder_records', 'occupancy_records', 'rental_details'
    )
    and policyname in (
      'Agents can create draft disclosures',
      'Agents can update unverified disclosures',
      'Agents can delete draft disclosures',
      'Agents can create structural reports',
      'Agents can update structural reports',
      'Agents can delete structural reports',
      'Agents can manage issues on their properties',
      'Agents can create builder records',
      'Agents can update builder records',
      'Agents can delete builder records',
      'Agents can manage occupancy records',
      'Agents can manage rental details'
    )
    and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL');

  if related_write_policy_count <> 12 then
    raise exception 'Expected Stage 3 related-table write policies are missing or changed; inspect before Stage 7.';
  end if;

  for existing_policy in
    select tablename, policyname, cmd, roles, qual, with_check
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'property_disclosures', 'structural_reports', 'property_issues',
        'builder_records', 'occupancy_records', 'rental_details'
      )
      and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  loop
    if existing_policy.policyname not in (
      'Agents can create draft disclosures',
      'Agents can update unverified disclosures',
      'Agents can delete draft disclosures',
      'Agents can create structural reports',
      'Agents can update structural reports',
      'Agents can delete structural reports',
      'Agents can manage issues on their properties',
      'Agents can create builder records',
      'Agents can update builder records',
      'Agents can delete builder records',
      'Agents can manage occupancy records',
      'Agents can manage rental details'
    ) then
      raise exception 'Unrecognized client-facing write policy %.%; inspect before Stage 7.',
        existing_policy.tablename, existing_policy.policyname;
    end if;
    if not (
      (existing_policy.tablename = 'property_disclosures' and (
        (existing_policy.policyname = 'Agents can create draft disclosures' and existing_policy.cmd = 'INSERT')
        or (existing_policy.policyname = 'Agents can update unverified disclosures' and existing_policy.cmd = 'UPDATE')
        or (existing_policy.policyname = 'Agents can delete draft disclosures' and existing_policy.cmd = 'DELETE')
      ))
      or (existing_policy.tablename = 'structural_reports' and (
        (existing_policy.policyname = 'Agents can create structural reports' and existing_policy.cmd = 'INSERT')
        or (existing_policy.policyname = 'Agents can update structural reports' and existing_policy.cmd = 'UPDATE')
        or (existing_policy.policyname = 'Agents can delete structural reports' and existing_policy.cmd = 'DELETE')
      ))
      or (existing_policy.tablename = 'property_issues'
        and existing_policy.policyname = 'Agents can manage issues on their properties'
        and existing_policy.cmd = 'ALL')
      or (existing_policy.tablename = 'builder_records' and (
        (existing_policy.policyname = 'Agents can create builder records' and existing_policy.cmd = 'INSERT')
        or (existing_policy.policyname = 'Agents can update builder records' and existing_policy.cmd = 'UPDATE')
        or (existing_policy.policyname = 'Agents can delete builder records' and existing_policy.cmd = 'DELETE')
      ))
      or (existing_policy.tablename = 'occupancy_records'
        and existing_policy.policyname = 'Agents can manage occupancy records'
        and existing_policy.cmd = 'ALL')
      or (existing_policy.tablename = 'rental_details'
        and existing_policy.policyname = 'Agents can manage rental details'
        and existing_policy.cmd = 'ALL')
    ) then
      raise exception 'Related-table policy %.% has an unexpected table or command; inspect before Stage 7.',
        existing_policy.tablename, existing_policy.policyname;
    end if;
    if existing_policy.roles <> array['authenticated'::name]
      or (coalesce(existing_policy.qual, '') || ' ' || coalesce(existing_policy.with_check, '')) not ilike '%is_property_agent%'
      or lower(coalesce(existing_policy.qual, '') || ' ' || coalesce(existing_policy.with_check, '')) like '%true%' then
      raise exception 'Related-table policy %.% has unexpected roles or owner predicate; inspect before Stage 7.',
        existing_policy.tablename, existing_policy.policyname;
    end if;
  end loop;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'agent_verifications'
      and policyname <> 'Agents can view their own verification'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  ) then
    raise exception 'Unrecognized agent_verifications policy exists; inspect it before Stage 7.';
  end if;

  for existing_policy in
    select policyname, cmd, roles, qual, with_check
    from pg_policies
    where schemaname = 'public'
      and tablename = 'agent_profiles'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  loop
    if existing_policy.policyname not in (
      'Anyone can view verified agent profiles',
      'Agents can view their own profile',
      'Users can create their own agent profile',
      'Agents can update their own profile'
    ) then
      raise exception 'Unrecognized agent_profiles policy "%"; inspect it before narrowing column grants.', existing_policy.policyname;
    end if;
    if existing_policy.policyname = 'Anyone can view verified agent profiles'
      and (existing_policy.cmd <> 'SELECT' or existing_policy.qual is null
        or existing_policy.qual not ilike '%is_verified_agent%'
        or not (existing_policy.roles @> array['anon'::name, 'authenticated'::name] and cardinality(existing_policy.roles) = 2)) then
      raise exception 'The verified public agent-profile policy has an unexpected command, role, or predicate.';
    end if;
    if existing_policy.policyname = 'Agents can view their own profile'
      and (existing_policy.cmd <> 'SELECT' or existing_policy.qual is null
        or existing_policy.qual not ilike '%profile_id%auth.uid%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'The agent owner read policy has an unexpected command, role, or predicate.';
    end if;
    if existing_policy.policyname = 'Users can create their own agent profile'
      and (existing_policy.cmd <> 'INSERT' or existing_policy.with_check is null
        or existing_policy.with_check not ilike '%profile_id%auth.uid%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'The agent profile insert policy has an unexpected command, role, or predicate.';
    end if;
    if existing_policy.policyname = 'Agents can update their own profile'
      and (existing_policy.cmd <> 'UPDATE' or existing_policy.qual is null or existing_policy.with_check is null
        or existing_policy.qual not ilike '%profile_id%auth.uid%'
        or existing_policy.with_check not ilike '%profile_id%auth.uid%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'The agent profile update policy has an unexpected command, role, or predicate.';
    end if;
  end loop;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'agent_verifications'
      and policyname = 'Agents can view their own verification'
      and (cmd <> 'SELECT' or qual is null or qual not ilike '%is_agent_owner%'
        or not (roles @> array['authenticated'::name] and cardinality(roles) = 1))
  ) then
    raise exception 'The agent_verifications owner policy has an unexpected command, role, or predicate.';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'agent_verifications'
      and policyname = 'Agents can view their own verification'
  ) then
    raise exception 'The expected owner-only agent_verifications read policy is missing.';
  end if;
end;
$$;

-- Preserve the existing owner, draft/submitted, and disclosure relationship
-- checks while requiring verified-agent status for every related-table write.
drop policy "Agents can create draft disclosures" on public.property_disclosures;
create policy "Agents can create draft disclosures"
on public.property_disclosures for insert to authenticated
with check (
  (select private.is_property_agent(property_id))
  and exists (
    select 1 from public.properties p
    where p.id = property_id and (select private.is_verified_agent(p.agent_id))
  )
  and status in ('DRAFT', 'SUBMITTED')
);

drop policy "Agents can update unverified disclosures" on public.property_disclosures;
create policy "Agents can update unverified disclosures"
on public.property_disclosures for update to authenticated
using (
  (select private.is_property_agent(property_id))
  and exists (
    select 1 from public.properties p
    where p.id = property_id and (select private.is_verified_agent(p.agent_id))
  )
  and status in ('DRAFT', 'SUBMITTED')
)
with check (
  (select private.is_property_agent(property_id))
  and exists (
    select 1 from public.properties p
    where p.id = property_id and (select private.is_verified_agent(p.agent_id))
  )
  and status in ('DRAFT', 'SUBMITTED')
);

drop policy "Agents can delete draft disclosures" on public.property_disclosures;
create policy "Agents can delete draft disclosures"
on public.property_disclosures for delete to authenticated
using (
  (select private.is_property_agent(property_id))
  and exists (
    select 1 from public.properties p
    where p.id = property_id and (select private.is_verified_agent(p.agent_id))
  )
  and status = 'DRAFT'
);

drop policy "Agents can create structural reports" on public.structural_reports;
create policy "Agents can create structural reports"
on public.structural_reports for insert to authenticated
with check (
  exists (
    select 1 from public.property_disclosures pd
    join public.properties p on p.id = pd.property_id
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

drop policy "Agents can update structural reports" on public.structural_reports;
create policy "Agents can update structural reports"
on public.structural_reports for update to authenticated
using (
  exists (
    select 1 from public.property_disclosures pd
    join public.properties p on p.id = pd.property_id
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
)
with check (
  exists (
    select 1 from public.property_disclosures pd
    join public.properties p on p.id = pd.property_id
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

drop policy "Agents can delete structural reports" on public.structural_reports;
create policy "Agents can delete structural reports"
on public.structural_reports for delete to authenticated
using (
  exists (
    select 1 from public.property_disclosures pd
    join public.properties p on p.id = pd.property_id
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

drop policy "Agents can manage issues on their properties" on public.property_issues;
create policy "Agents can manage issues on their properties"
on public.property_issues for all to authenticated
using (
  exists (
    select 1 from public.structural_reports sr
    join public.property_disclosures pd on pd.id = sr.disclosure_id
    join public.properties p on p.id = pd.property_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
)
with check (
  exists (
    select 1 from public.structural_reports sr
    join public.property_disclosures pd on pd.id = sr.disclosure_id
    join public.properties p on p.id = pd.property_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(pd.property_id))
      and (select private.is_verified_agent(p.agent_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

drop policy "Agents can create builder records" on public.builder_records;
create policy "Agents can create builder records"
on public.builder_records for insert to authenticated
with check (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

drop policy "Agents can update builder records" on public.builder_records;
create policy "Agents can update builder records"
on public.builder_records for update to authenticated
using (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
)
with check (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

drop policy "Agents can delete builder records" on public.builder_records;
create policy "Agents can delete builder records"
on public.builder_records for delete to authenticated
using (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

drop policy "Agents can manage occupancy records" on public.occupancy_records;
create policy "Agents can manage occupancy records"
on public.occupancy_records for all to authenticated
using (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
)
with check (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

drop policy "Agents can manage rental details" on public.rental_details;
create policy "Agents can manage rental details"
on public.rental_details for all to authenticated
using (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
)
with check (
  exists (
    select 1 from public.properties p where p.id = property_id
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

-- Restrict the legacy licence column and its writes; submitted credentials live
-- only in the applicant-owned/private review workflow below.
revoke all on table public.agent_profiles from anon, authenticated;
grant select (id, display_name, avatar_url, bio, specializations, years_experience, deal_count, rating)
  on table public.agent_profiles to anon;
grant select (id, profile_id, display_name, avatar_url, bio, specializations, years_experience, deal_count, rating)
  on table public.agent_profiles to authenticated;
grant insert (profile_id, display_name) on table public.agent_profiles to authenticated;
grant update (display_name, avatar_url, bio, specializations, years_experience)
  on table public.agent_profiles to authenticated;

-- Applicants may read their status only; reviewer identity and notes are not
-- selectable through the legacy verification table.
revoke all on table public.agent_verifications from anon, authenticated;
grant select (id, agent_id, status, created_at) on table public.agent_verifications to authenticated;

create table public.agent_verification_applications (
  id uuid primary key default gen_random_uuid(),
  application_number bigint generated always as identity unique,
  agent_id uuid not null references public.agent_profiles(id) on delete restrict,
  full_name text not null,
  agency_name text,
  jurisdiction text not null,
  credential_name text,
  credential_number text,
  status text not null default 'PENDING'
    check (status in ('PENDING', 'CHANGES_REQUESTED', 'REJECTED', 'VERIFIED')),
  applicant_feedback text,
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  constraint agent_verification_application_full_name_length check (char_length(btrim(full_name)) between 2 and 120),
  constraint agent_verification_application_agency_length check (agency_name is null or char_length(btrim(agency_name)) between 1 and 160),
  constraint agent_verification_application_jurisdiction_length check (char_length(btrim(jurisdiction)) between 2 and 120),
  constraint agent_verification_application_credential_pair check ((credential_name is null) = (credential_number is null)),
  constraint agent_verification_application_credential_name_length check (credential_name is null or char_length(btrim(credential_name)) between 1 and 120),
  constraint agent_verification_application_credential_number_length check (credential_number is null or char_length(btrim(credential_number)) between 1 and 120),
  constraint agent_verification_application_feedback_length check (applicant_feedback is null or char_length(btrim(applicant_feedback)) between 1 and 2000)
);

create index agent_verification_applications_agent_submitted_idx
  on public.agent_verification_applications(agent_id, application_number desc);
create index agent_verification_applications_pending_idx
  on public.agent_verification_applications(submitted_at, id)
  where status = 'PENDING';
create unique index agent_verification_applications_one_pending_per_agent_idx
  on public.agent_verification_applications(agent_id)
  where status = 'PENDING';

alter table public.agent_verification_applications enable row level security;
revoke all on table public.agent_verification_applications from public, anon, authenticated;
grant select on table public.agent_verification_applications to authenticated;
create policy "Agents can view their own verification applications"
  on public.agent_verification_applications
  for select to authenticated
  using ((select private.is_agent_owner(agent_id)));

create schema if not exists private;
create table private.propvault_admin_memberships (
  profile_id uuid primary key references public.profiles(id) on delete restrict,
  provisioned_at timestamptz not null default now(),
  provisioned_by text not null default 'database_owner'
);
alter table private.propvault_admin_memberships enable row level security;
revoke all on table private.propvault_admin_memberships from public, anon, authenticated, service_role;

create table private.agent_verification_decisions (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.agent_verification_applications(id) on delete restrict,
  from_status text,
  to_status text not null check (to_status in ('PENDING', 'CHANGES_REQUESTED', 'REJECTED', 'VERIFIED')),
  applicant_feedback text,
  reviewer_notes text,
  actor_profile_id uuid references public.profiles(id) on delete set null,
  actor_type text not null check (actor_type in ('APPLICANT', 'ADMIN')),
  created_at timestamptz not null default now()
);
create index agent_verification_decisions_application_created_idx
  on private.agent_verification_decisions(application_id, created_at, id);
alter table private.agent_verification_decisions enable row level security;
revoke all on table private.agent_verification_decisions from public, anon, authenticated, service_role;

create or replace function private.prevent_agent_verification_decision_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Agent verification decision history is append-only.';
end;
$$;
revoke all on function private.prevent_agent_verification_decision_mutation() from public, anon, authenticated;
create trigger agent_verification_decisions_append_only
  before update or delete on private.agent_verification_decisions
  for each row execute function private.prevent_agent_verification_decision_mutation();

create or replace function private.is_propvault_admin(target_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select target_profile_id = (select auth.uid())
    and exists (
      select 1 from private.propvault_admin_memberships m
      where m.profile_id = target_profile_id
    );
$$;
revoke all on function private.is_propvault_admin(uuid) from public, anon, authenticated;

create or replace function public.is_current_user_propvault_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_propvault_admin((select auth.uid()));
$$;
revoke all on function public.is_current_user_propvault_admin() from public, anon;
grant execute on function public.is_current_user_propvault_admin() to authenticated;

create or replace function public.submit_agent_verification_application(
  p_full_name text,
  p_display_name text,
  p_agency_name text,
  p_jurisdiction text,
  p_credential_name text default null,
  p_credential_number text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  applicant_id uuid := (select auth.uid());
  target_agent_id uuid;
  latest_application_status text;
  latest_verification_status text;
  application_id uuid;
  normalized_full_name text := nullif(btrim(p_full_name), '');
  normalized_display_name text := nullif(btrim(p_display_name), '');
  normalized_agency_name text := nullif(btrim(p_agency_name), '');
  normalized_jurisdiction text := nullif(btrim(p_jurisdiction), '');
  normalized_credential_name text := nullif(btrim(p_credential_name), '');
  normalized_credential_number text := nullif(btrim(p_credential_number), '');
begin
  if applicant_id is null then
    raise exception 'Sign in before submitting an agent application.' using errcode = '28000';
  end if;
  if not exists (
    select 1 from auth.users u
    where u.id = applicant_id and u.email_confirmed_at is not null
  ) then
    raise exception 'Confirm your email before submitting an agent application.' using errcode = '28000';
  end if;
  if normalized_full_name is null or char_length(normalized_full_name) not between 2 and 120 then
    raise exception 'Enter your full name using 2 to 120 characters.' using errcode = '22023';
  end if;
  if normalized_display_name is null or char_length(normalized_display_name) not between 2 and 100 then
    raise exception 'Enter a public display name using 2 to 100 characters.' using errcode = '22023';
  end if;
  if normalized_agency_name is not null and char_length(normalized_agency_name) > 160 then
    raise exception 'Keep your agency or business name under 160 characters.' using errcode = '22023';
  end if;
  if normalized_jurisdiction is null or char_length(normalized_jurisdiction) not between 2 and 120 then
    raise exception 'Enter the jurisdiction where you work.' using errcode = '22023';
  end if;
  if normalized_credential_name is not null and char_length(normalized_credential_name) not between 1 and 120 then
    raise exception 'Keep the credential name under 120 characters.' using errcode = '22023';
  end if;
  if normalized_credential_number is not null and char_length(normalized_credential_number) not between 1 and 120 then
    raise exception 'Keep the credential number under 120 characters.' using errcode = '22023';
  end if;
  if (normalized_credential_name is null) <> (normalized_credential_number is null) then
    raise exception 'Enter both credential fields, or leave both empty if they do not apply.' using errcode = '22023';
  end if;

  perform 1
  from public.profiles p
  where p.id = applicant_id
  for update;
  if not found then
    raise exception 'The account profile could not be found.' using errcode = 'P0002';
  end if;

  -- Keep account/profile changes, the application, the authorization ledger,
  -- and its audit event in one transaction. A failed submission leaves none.
  update public.profiles
  set full_name = normalized_full_name, updated_at = now()
  where id = applicant_id;

  insert into public.agent_profiles (profile_id, display_name)
  values (applicant_id, normalized_display_name)
  on conflict (profile_id) do update
    set display_name = excluded.display_name, updated_at = now()
  returning id into target_agent_id;

  select a.status into latest_application_status
  from public.agent_verification_applications a
  where a.agent_id = target_agent_id
  order by a.application_number desc
  limit 1
  for update;

  if latest_application_status = 'PENDING' then
    raise exception 'An agent application is already awaiting review.' using errcode = '23505';
  elsif latest_application_status = 'VERIFIED' then
    raise exception 'This agent profile is already verified.' using errcode = '55000';
  elsif latest_application_status = 'REJECTED' then
    raise exception 'This application was rejected. Contact Propvault support for next steps.' using errcode = '55000';
  elsif latest_application_status = 'CHANGES_REQUESTED' then
    -- A changed application is retained; the resubmission creates a new row.
    null;
  elsif latest_application_status is null then
    select av.status::text into latest_verification_status
    from public.agent_verifications av
    where av.agent_id = target_agent_id
    order by av.created_at desc, av.id desc
    limit 1;

    if latest_verification_status = 'VERIFIED' then
      raise exception 'This agent profile is already verified.' using errcode = '55000';
    elsif latest_verification_status = 'REJECTED' then
      raise exception 'This legacy verification was rejected. Contact Propvault support for next steps.' using errcode = '55000';
    elsif latest_verification_status = 'PENDING' then
      raise exception 'A legacy verification is already awaiting review. Contact Propvault support for next steps.' using errcode = '55000';
    end if;
  end if;

  insert into public.agent_verification_applications (
    agent_id, full_name, agency_name, jurisdiction, credential_name, credential_number, status
  ) values (
    target_agent_id, normalized_full_name, normalized_agency_name,
    normalized_jurisdiction, normalized_credential_name, normalized_credential_number, 'PENDING'
  ) returning id into application_id;

  insert into public.agent_verifications (agent_id, status, verified_at, verified_by, notes)
  values (target_agent_id, 'PENDING', null, null, null);

  insert into private.agent_verification_decisions (
    application_id, from_status, to_status, actor_profile_id, actor_type
  ) values (application_id, null, 'PENDING', applicant_id, 'APPLICANT');

  return application_id;
end;
$$;
revoke all on function public.submit_agent_verification_application(text, text, text, text, text, text) from public, anon;
grant execute on function public.submit_agent_verification_application(text, text, text, text, text, text) to authenticated;

create or replace function public.admin_list_pending_agent_applications()
returns table (
  application_id uuid,
  full_name text,
  agency_name text,
  jurisdiction text,
  submitted_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_propvault_admin((select auth.uid())) then
    raise exception 'Administrator access is required.' using errcode = '42501';
  end if;

  return query
  select a.id, a.full_name, a.agency_name, a.jurisdiction, a.submitted_at
  from public.agent_verification_applications a
  join public.agent_profiles ap on ap.id = a.agent_id
  where a.status = 'PENDING'
    and ap.profile_id <> (select auth.uid())
  order by a.submitted_at asc, a.id asc;
end;
$$;
revoke all on function public.admin_list_pending_agent_applications() from public, anon;
grant execute on function public.admin_list_pending_agent_applications() to authenticated;

create or replace function public.admin_get_agent_application(p_application_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if not private.is_propvault_admin((select auth.uid())) then
    raise exception 'Administrator access is required.' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'application', jsonb_build_object(
      'id', a.id,
      'agent_id', a.agent_id,
      'full_name', a.full_name,
      'agency_name', a.agency_name,
      'jurisdiction', a.jurisdiction,
      'credential_name', a.credential_name,
      'credential_number', a.credential_number,
      'status', a.status,
      'applicant_feedback', a.applicant_feedback,
      'submitted_at', a.submitted_at,
      'reviewed_at', a.reviewed_at
    ),
    'history', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', d.id,
        'from_status', d.from_status,
        'to_status', d.to_status,
        'applicant_feedback', d.applicant_feedback,
        'reviewer_notes', d.reviewer_notes,
        'actor_profile_id', d.actor_profile_id,
        'actor_type', d.actor_type,
        'created_at', d.created_at
      ) order by d.created_at asc, d.id asc)
      from private.agent_verification_decisions d
      where d.application_id = a.id
    ), '[]'::jsonb)
  ) into result
  from public.agent_verification_applications a
  join public.agent_profiles ap on ap.id = a.agent_id
  where a.id = p_application_id
    and ap.profile_id <> (select auth.uid());

  return result;
end;
$$;
revoke all on function public.admin_get_agent_application(uuid) from public, anon;
grant execute on function public.admin_get_agent_application(uuid) to authenticated;

create or replace function public.admin_review_agent_application(
  p_application_id uuid,
  p_decision text,
  p_applicant_feedback text,
  p_reviewer_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  reviewer_id uuid := (select auth.uid());
  target_agent_id uuid;
  applicant_profile_id uuid;
  current_status text;
  normalized_feedback text := nullif(btrim(p_applicant_feedback), '');
  normalized_notes text := nullif(btrim(p_reviewer_notes), '');
begin
  if reviewer_id is null or not private.is_propvault_admin(reviewer_id) then
    raise exception 'Administrator access is required.' using errcode = '42501';
  end if;
  if p_decision is null or p_decision not in ('VERIFIED', 'REJECTED', 'CHANGES_REQUESTED') then
    raise exception 'Choose a supported application decision.' using errcode = '22023';
  end if;
  if p_decision in ('REJECTED', 'CHANGES_REQUESTED')
    and (normalized_feedback is null or char_length(normalized_feedback) < 2 or char_length(normalized_feedback) > 2000) then
    raise exception 'Provide an applicant-facing reason using 2 to 2000 characters.' using errcode = '22023';
  end if;
  if normalized_feedback is not null and char_length(normalized_feedback) > 2000 then
    raise exception 'Keep applicant-facing feedback under 2000 characters.' using errcode = '22023';
  end if;
  if normalized_notes is not null and char_length(normalized_notes) > 4000 then
    raise exception 'Keep private reviewer notes under 4000 characters.' using errcode = '22023';
  end if;

  select a.agent_id, ap.profile_id, a.status
  into target_agent_id, applicant_profile_id, current_status
  from public.agent_verification_applications a
  join public.agent_profiles ap on ap.id = a.agent_id
  where a.id = p_application_id
  for update of a;

  if target_agent_id is null then
    raise exception 'Agent application not found.' using errcode = 'P0002';
  end if;
  if applicant_profile_id = reviewer_id then
    raise exception 'You cannot review your own agent application.' using errcode = '42501';
  end if;
  if current_status <> 'PENDING' then
    raise exception 'Only pending applications can be reviewed.' using errcode = '55000';
  end if;

  update public.agent_verification_applications
  set status = p_decision,
      applicant_feedback = normalized_feedback,
      reviewed_at = now()
  where id = p_application_id;

  insert into private.agent_verification_decisions (
    application_id, from_status, to_status, applicant_feedback,
    reviewer_notes, actor_profile_id, actor_type
  ) values (
    p_application_id, current_status, p_decision, normalized_feedback,
    normalized_notes, reviewer_id, 'ADMIN'
  );

  -- Keep the legacy gate used by migration 0006 authoritative. A change request
  -- remains unverified; only an explicit approval appends VERIFIED.
  if p_decision in ('VERIFIED', 'REJECTED') then
    insert into public.agent_verifications (agent_id, status, verified_at, verified_by, notes)
    values (
      target_agent_id,
      p_decision::public.verification_status,
      case when p_decision = 'VERIFIED' then now() else null end,
      case when p_decision = 'VERIFIED' then reviewer_id else null end,
      normalized_notes
    );
  end if;
end;
$$;
revoke all on function public.admin_review_agent_application(uuid, text, text, text) from public, anon;
grant execute on function public.admin_review_agent_application(uuid, text, text, text) to authenticated;
commit;