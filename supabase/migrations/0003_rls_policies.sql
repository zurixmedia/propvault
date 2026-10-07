-- ============================================================
-- Propvault
-- Stage 2.4B — Row Level Security
-- ============================================================

-- ------------------------------------------------------------
-- 1. Private helper schema
-- ------------------------------------------------------------

create schema if not exists private;


-- ------------------------------------------------------------
-- 2. Security-definer helper functions
-- ------------------------------------------------------------

create or replace function private.is_agent_owner(
  target_agent_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.agent_profiles ap
    where ap.id = target_agent_id
      and ap.profile_id = (select auth.uid())
  );
$$;


create or replace function private.is_property_agent(
  target_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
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


create or replace function private.is_verified_agent(
  target_agent_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (
      select av.status = 'VERIFIED'
      from public.agent_verifications av
      where av.agent_id = target_agent_id
      order by av.created_at desc
      limit 1
    ),
    false
  );
$$;


create or replace function private.is_public_property(
  target_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.properties p
    where p.id = target_property_id
      and p.status = 'PUBLISHED'
  );
$$;


create or replace function private.has_verified_disclosure(
  target_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.property_disclosures pd
    where pd.property_id = target_property_id
      and pd.status = 'VERIFIED'
  );
$$;


create or replace function private.can_publish_property(
  target_property_id uuid,
  target_agent_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    private.is_verified_agent(target_agent_id)
    and exists (
      select 1
      from public.property_disclosures pd
      where pd.property_id = target_property_id
        and pd.status = 'VERIFIED'
    );
$$;


-- ------------------------------------------------------------
-- 3. Restrict access to helper functions
-- ------------------------------------------------------------

revoke execute on function private.is_agent_owner(uuid)
from public;

revoke execute on function private.is_property_agent(uuid)
from public;

revoke execute on function private.is_verified_agent(uuid)
from public;

revoke execute on function private.is_public_property(uuid)
from public;

revoke execute on function private.has_verified_disclosure(uuid)
from public;

revoke execute on function private.can_publish_property(uuid, uuid)
from public;

grant execute on function private.is_agent_owner(uuid)
to authenticated;

grant execute on function private.is_property_agent(uuid)
to authenticated;

grant execute on function private.is_verified_agent(uuid)
to anon, authenticated;

grant execute on function private.is_public_property(uuid)
to anon, authenticated;

grant execute on function private.has_verified_disclosure(uuid)
to anon, authenticated;

grant execute on function private.can_publish_property(uuid, uuid)
to authenticated;


-- ------------------------------------------------------------
-- 4. Enable RLS on every current public application table
-- ------------------------------------------------------------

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


-- ------------------------------------------------------------
-- 5. Remove broad client grants
-- ------------------------------------------------------------

revoke all on table public.profiles
from anon, authenticated;

revoke all on table public.agent_profiles
from anon, authenticated;

revoke all on table public.agent_verifications
from anon, authenticated;

revoke all on table public.properties
from anon, authenticated;

revoke all on table public.property_images
from anon, authenticated;

revoke all on table public.property_disclosures
from anon, authenticated;

revoke all on table public.structural_reports
from anon, authenticated;

revoke all on table public.property_issues
from anon, authenticated;

revoke all on table public.builder_records
from anon, authenticated;

revoke all on table public.occupancy_records
from anon, authenticated;

revoke all on table public.property_documents
from anon, authenticated;

revoke all on table public.rental_details
from anon, authenticated;


-- ------------------------------------------------------------
-- 6. Profiles
-- ------------------------------------------------------------

grant select, insert, update
on table public.profiles
to authenticated;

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


-- ------------------------------------------------------------
-- 7. Agent profiles
-- ------------------------------------------------------------

grant select
on table public.agent_profiles
to anon, authenticated;

grant insert, update
on table public.agent_profiles
to authenticated;

create policy "Anyone can view verified agent profiles"
on public.agent_profiles
for select
to anon, authenticated
using (
  (select private.is_verified_agent(id))
);

create policy "Agents can view their own profile"
on public.agent_profiles
for select
to authenticated
using (
  profile_id = (select auth.uid())
);

create policy "Users can create their own agent profile"
on public.agent_profiles
for insert
to authenticated
with check (
  profile_id = (select auth.uid())
);

create policy "Agents can update their own profile"
on public.agent_profiles
for update
to authenticated
using (
  profile_id = (select auth.uid())
)
with check (
  profile_id = (select auth.uid())
);


-- ------------------------------------------------------------
-- 8. Agent verifications
-- ------------------------------------------------------------

grant select
on table public.agent_verifications
to authenticated;

create policy "Agents can view their own verification"
on public.agent_verifications
for select
to authenticated
using (
  (select private.is_agent_owner(agent_id))
);

-- No client insert/update/delete policies.
-- Verification decisions remain administrative.


-- ------------------------------------------------------------
-- 9. Properties
-- ------------------------------------------------------------

grant select
on table public.properties
to anon, authenticated;

grant insert, update, delete
on table public.properties
to authenticated;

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

create policy "Agents can create draft properties"
on public.properties
for insert
to authenticated
with check (
  agent_id is not null
  and (select private.is_agent_owner(agent_id))
  and status = 'DRAFT'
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
  and (
    status in ('DRAFT', 'ARCHIVED')
    or (
      status = 'PUBLISHED'
      and (select private.can_publish_property(id, agent_id))
    )
  )
);

create policy "Agents can delete non-published properties"
on public.properties
for delete
to authenticated
using (
  (select private.is_property_agent(id))
  and status <> 'PUBLISHED'
);


-- ------------------------------------------------------------
-- 10. Property images
-- ------------------------------------------------------------

grant select
on table public.property_images
to anon, authenticated;

grant insert, update, delete
on table public.property_images
to authenticated;

create policy "Anyone can view images for published properties"
on public.property_images
for select
to anon, authenticated
using (
  (select private.is_public_property(property_id))
);

create policy "Agents can add images to their properties"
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


-- ------------------------------------------------------------
-- 11. Property disclosures
-- ------------------------------------------------------------

grant select
on table public.property_disclosures
to anon, authenticated;

grant insert, update, delete
on table public.property_disclosures
to authenticated;

create policy "Anyone can view verified disclosures for published properties"
on public.property_disclosures
for select
to anon, authenticated
using (
  status = 'VERIFIED'
  and (select private.is_public_property(property_id))
);

create policy "Agents can view their own disclosures"
on public.property_disclosures
for select
to authenticated
using (
  (select private.is_property_agent(property_id))
);

create policy "Agents can create draft disclosures"
on public.property_disclosures
for insert
to authenticated
with check (
  (select private.is_property_agent(property_id))
  and status in ('DRAFT', 'SUBMITTED')
);

create policy "Agents can update unverified disclosures"
on public.property_disclosures
for update
to authenticated
using (
  (select private.is_property_agent(property_id))
  and status in ('DRAFT', 'SUBMITTED')
)
with check (
  (select private.is_property_agent(property_id))
  and status in ('DRAFT', 'SUBMITTED')
);

create policy "Agents can delete draft disclosures"
on public.property_disclosures
for delete
to authenticated
using (
  (select private.is_property_agent(property_id))
  and status = 'DRAFT'
);


-- ------------------------------------------------------------
-- 12. Structural reports
-- ------------------------------------------------------------

grant select
on table public.structural_reports
to anon, authenticated;

grant insert, update, delete
on table public.structural_reports
to authenticated;

create policy "Anyone can view structural reports for verified properties"
on public.structural_reports
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and pd.status = 'VERIFIED'
      and (select private.is_public_property(pd.property_id))
  )
);

create policy "Agents can view their structural reports"
on public.structural_reports
for select
to authenticated
using (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
  )
);

create policy "Agents can create structural reports"
on public.structural_reports
for insert
to authenticated
with check (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

create policy "Agents can update structural reports"
on public.structural_reports
for update
to authenticated
using (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
)
with check (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);

create policy "Agents can delete structural reports"
on public.structural_reports
for delete
to authenticated
using (
  exists (
    select 1
    from public.property_disclosures pd
    where pd.id = disclosure_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);


-- ------------------------------------------------------------
-- 13. Property issues
-- ------------------------------------------------------------

grant select
on table public.property_issues
to anon, authenticated;

grant insert, update, delete
on table public.property_issues
to authenticated;

create policy "Anyone can view issues for verified properties"
on public.property_issues
for select
to anon, authenticated
using (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures pd
      on pd.id = sr.disclosure_id
    where sr.id = structural_report_id
      and pd.status = 'VERIFIED'
      and (select private.is_public_property(pd.property_id))
  )
);

create policy "Agents can manage issues on their properties"
on public.property_issues
for all
to authenticated
using (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures pd
      on pd.id = sr.disclosure_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
)
with check (
  exists (
    select 1
    from public.structural_reports sr
    join public.property_disclosures pd
      on pd.id = sr.disclosure_id
    where sr.id = structural_report_id
      and (select private.is_property_agent(pd.property_id))
      and pd.status in ('DRAFT', 'SUBMITTED')
  )
);


-- ------------------------------------------------------------
-- 14. Builder records
-- ------------------------------------------------------------

grant select
on table public.builder_records
to anon, authenticated;

grant insert, update, delete
on table public.builder_records
to authenticated;

create policy "Anyone can view builder records for verified properties"
on public.builder_records
for select
to anon, authenticated
using (
  (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

create policy "Agents can view builder records"
on public.builder_records
for select
to authenticated
using (
  (select private.is_property_agent(property_id))
);

create policy "Agents can create builder records"
on public.builder_records
for insert
to authenticated
with check (
  (select private.is_property_agent(property_id))
);

create policy "Agents can update builder records"
on public.builder_records
for update
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);

create policy "Agents can delete builder records"
on public.builder_records
for delete
to authenticated
using (
  (select private.is_property_agent(property_id))
);


-- ------------------------------------------------------------
-- 15. Occupancy records
-- ------------------------------------------------------------

grant select
on table public.occupancy_records
to anon, authenticated;

grant insert, update, delete
on table public.occupancy_records
to authenticated;

create policy "Anyone can view occupancy records for verified properties"
on public.occupancy_records
for select
to anon, authenticated
using (
  (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

create policy "Agents can manage occupancy records"
on public.occupancy_records
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- ------------------------------------------------------------
-- 16. Property documents
-- ------------------------------------------------------------

grant select
on table public.property_documents
to anon, authenticated;

grant insert, update, delete
on table public.property_documents
to authenticated;

create policy "Anyone can view document metadata for verified properties"
on public.property_documents
for select
to anon, authenticated
using (
  (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

create policy "Agents can manage property documents"
on public.property_documents
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- ------------------------------------------------------------
-- 17. Rental details
-- ------------------------------------------------------------

grant select
on table public.rental_details
to anon, authenticated;

grant insert, update, delete
on table public.rental_details
to authenticated;

create policy "Anyone can view rental details for verified properties"
on public.rental_details
for select
to anon, authenticated
using (
  (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

create policy "Agents can manage rental details"
on public.rental_details
for all
to authenticated
using (
  (select private.is_property_agent(property_id))
)
with check (
  (select private.is_property_agent(property_id))
);


-- ------------------------------------------------------------
-- 18. Supporting indexes for RLS lookups
-- ------------------------------------------------------------

create index if not exists agent_verifications_agent_created_idx
on public.agent_verifications(agent_id, created_at desc);