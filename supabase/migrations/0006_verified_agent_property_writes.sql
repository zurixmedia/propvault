-- Property write access must match the verified-agent gate used by the app.
-- This migration is intentionally separate from the unapplied Stage 6 storage
-- migration; review and apply migrations in order through the normal process.

drop policy if exists "Agents can create draft properties" on public.properties;
create policy "Agents can create draft properties"
on public.properties
for insert
to authenticated
with check (
  agent_id is not null
  and (select private.is_agent_owner(agent_id))
  and (select private.is_verified_agent(agent_id))
  and status = 'DRAFT'
);

drop policy if exists "Agents can update their own properties" on public.properties;
create policy "Agents can update their own properties"
on public.properties
for update
to authenticated
using (
  (select private.is_property_agent(id))
  and (select private.is_verified_agent(agent_id))
)
with check (
  agent_id is not null
  and (select private.is_agent_owner(agent_id))
  and (select private.is_verified_agent(agent_id))
  and (
    status in ('DRAFT', 'ARCHIVED')
    or (
      status = 'PUBLISHED'
      and (select private.can_publish_property(id, agent_id))
    )
  )
);

drop policy if exists "Agents can delete non-published properties" on public.properties;
create policy "Agents can delete non-published properties"
on public.properties
for delete
to authenticated
using (
  (select private.is_property_agent(id))
  and (select private.is_verified_agent(agent_id))
  and status <> 'PUBLISHED'
);
