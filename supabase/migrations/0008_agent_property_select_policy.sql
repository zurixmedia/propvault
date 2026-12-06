-- 0008: let an agent read back their own property in the same statement that creates it.
--
-- Problem: supabase-js .insert(...).select("id") runs INSERT ... RETURNING, which also
-- applies the SELECT policy to the new row. The old policy called
-- private.is_property_agent(id), a STABLE function that looks the property up in the
-- table. A stable function cannot see the row being inserted by the same statement, so
-- the lookup returned false and the whole insert was rejected with
-- "new row violates row-level security policy".
--
-- Fix: decide from the row's own agent_id column instead of re-querying the table.
-- Who can see which rows does not change: only the owning agent's own properties.

do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'properties'
      and policyname = 'Agents can view their own properties'
      and cmd = 'SELECT'
  ) then
    raise exception 'Expected policy "Agents can view their own properties" is missing; inspect before applying 0008.';
  end if;
end;
$$;

drop policy "Agents can view their own properties" on public.properties;
create policy "Agents can view their own properties"
on public.properties
for select
to authenticated
using (
  (select private.is_agent_owner(agent_id))
);
