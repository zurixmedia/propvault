-- =========================================================
-- PRIVATE AUTHORIZATION HELPERS
-- =========================================================

create schema if not exists private;

create function private.is_agent_owner(target_agent_id uuid)
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select exists (
    select 1
    from public.agent_profiles ap
    where ap.id = target_agent_id
      and ap.profile_id = (select auth.uid())
  );
$$;

revoke execute on function private.is_agent_owner(uuid) from public;
grant execute on function private.is_agent_owner(uuid) to authenticated;


create function private.is_property_agent(target_property_id uuid)
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select exists (
    select 1
    from public.properties p
    join public.agent_profiles ap
      on ap.id = p.agent_id
    where p.id = target_property_id
      and ap.profile_id = (select auth.uid())
  );
$$;

revoke execute on function private.is_property_agent(uuid) from public;
grant execute on function private.is_property_agent(uuid) to authenticated;


-- =========================================================
-- ENABLE RLS
-- =========================================================

alter table public.profiles enable row level security;
alter table public.agent_profiles enable row level security;
alter table public.agent_verifications enable row level security;
alter table public.properties enable row level security;
alter table public.property_images enable row level security;
alter table public.property_disclosures enable row level security;
alter table public.structural_reports enable row level security;
alter table public.property_issues enable row level security;
alter table public.builder_records enable row level security;
alter table public.occupancy_records enable row level security;
alter table public.property_documents enable row level security;
alter table public.rental_details enable row level security;


-- =========================================================
-- PROFILES
-- =========================================================

create policy "Users can view their own profile"
on public.profiles
for select
to authenticated
using (
  id = (select auth.uid())
);

create policy "Users can create their own profile"
on public.profiles
for insert
to authenticated
with check (
  id = (select auth.uid())
);

create policy "Users can update their own profile"
on public.profiles
for update
to authenticated
using (
  id = (select auth.uid())
)
with check (
  id = (select auth.uid())
);


-- =========================================================
-- AGENT PROFILES
-- =========================================================

create policy "Authenticated users can view agent profiles"
on public.agent_profiles
for select
to authenticated
using (true);

create policy "Agents can create their own agent profile"
on public.agent_profiles
for insert
to authenticated
with check (
  profile_id = (select auth.uid())
);

create policy "Agents can update their own agent profile"
on public.agent_profiles
for update
to authenticated
using (
  profile_id = (select auth.uid())
)
with check (
  profile_id = (select auth.uid())
);


-- =========================================================
-- AGENT VERIFICATIONS
-- =========================================================

-- No client-facing insert/update/delete policies yet.
-- Verification will be an administrative operation.


-- =========================================================
-- PROPERTIES
-- =========================================================

create policy "Anyone can view published properties"
on public.properties
for select
to anon, authenticated
using (
  status = 'PUBLISHED'
);

create policy "Agents can view their own properties"
on public.properties
for select
to authenticated
using (
  (select private.is_property_agent(id))
);

create policy "Agents can create properties"
on public.properties
for insert
to authenticated
with check (
  agent_id is not null
  and (select private.is_agent_owner(agent_id))
);

create policy "Agents can update their own properties"
on public.properties
for update
to authenticated
using (
  (select private.is_property_agent(id))
)
with check (
  agent_id is not null
  and (select private.is_agent_owner(agent_id))
);

create policy "Agents can delete their own properties"
on public.properties
for delete
to authenticated
using (
  (select private.is_property_agent(id))
);


-- =========================================================
-- PROPERTY IMAGES
-- =========================================================

create policy "Anyone can view images for published properties"
on public.property_images
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their property images"
on public.property_images
for insert
to authenticated
with check (
  (select private.is_property_agent(property_id))
);

create policy "Agents can update their property images"
on public.property_images
for update
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);

create policy "Agents can delete their property images"
on public.property_images
for delete
to authenticated
using (
  (select private.is_property_agent(property_id))
);


-- =========================================================
-- PROPERTY DISCLOSURES
-- =========================================================

create policy "Anyone can view published disclosures"
on public.property_disclosures
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can view their own disclosures"
on public.property_disclosures
for select
to authenticated
using (
  (select private.is_property_agent(property_id))
);

create policy "Agents can create their property disclosure"
on public.property_disclosures
for insert
to authenticated
with check (
  (select private.is_property_agent(property_id))
);

create policy "Agents can update their property disclosure"
on public.property_disclosures
for update
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- =========================================================
-- STRUCTURAL REPORTS
-- =========================================================

create policy "Anyone can view structural reports for published properties"
on public.structural_reports
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.property_disclosures d
    join public.properties p
      on p.id = d.property_id
    where d.id = disclosure_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their structural reports"
on public.structural_reports
for all
to authenticated
using (
  exists (
    select 1
    from public.property_disclosures d
    where d.id = disclosure_id
      and (select private.is_property_agent(d.property_id))
  )
)
with check (
  exists (
    select 1
    from public.property_disclosures d
    where d.id = disclosure_id
      and (select private.is_property_agent(d.property_id))
  )
);


-- =========================================================
-- PROPERTY ISSUES
-- =========================================================

create policy "Anyone can view issues for published properties"
on public.property_issues
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures d
      on d.id = sr.disclosure_id
    join public.properties p
      on p.id = d.property_id
    where sr.id = structural_report_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their property issues"
on public.property_issues
for all
to authenticated
using (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures d
      on d.id = sr.disclosure_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(d.property_id))
  )
)
with check (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures d
      on d.id = sr.disclosure_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(d.property_id))
  )
);


-- =========================================================
-- BUILDER RECORDS
-- =========================================================

create policy "Anyone can view builder records for published properties"
on public.builder_records
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their builder records"
on public.builder_records
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- =========================================================
-- OCCUPANCY HISTORY
-- =========================================================

create policy "Anyone can view occupancy history for published properties"
on public.occupancy_records
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their occupancy records"
on public.occupancy_records
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- =========================================================
-- PROPERTY DOCUMENTS
-- =========================================================

create policy "Anyone can view documents for published properties"
on public.property_documents
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their property documents"
on public.property_documents
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- =========================================================
-- RENTAL DETAILS
-- =========================================================

create policy "Anyone can view rental details for published properties"
on public.rental_details
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.properties p
    where p.id = property_id
      and p.status = 'PUBLISHED'
  )
);

create policy "Agents can manage their rental details"
on public.rental_details
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);