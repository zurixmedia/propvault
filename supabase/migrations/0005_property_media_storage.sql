-- Private property media storage. Existing buckets are never overwritten.
-- Reconcile any bucket or policy mismatch manually before applying.

alter table public.property_documents
  add column if not exists visibility text;

-- Validate the existing column without rewriting data or removing constraints.
do $$
declare
  existing_check record;
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'property_documents'
      and column_name = 'visibility'
      and data_type <> 'text'
  ) then
    raise exception 'property_documents.visibility must be text; reconcile its custom type before applying Stage 6.';
  end if;

  if exists (
    select 1 from public.property_documents
    where visibility is null or visibility not in ('PRIVATE', 'PUBLIC')
  ) then
    raise exception 'property_documents.visibility contains null or unsupported values; review and explicitly reconcile those rows before applying Stage 6.';
  end if;

  for existing_check in
    select conname, pg_get_constraintdef(oid) as definition
    from pg_constraint
    where conrelid = 'public.property_documents'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%visibility%'
  loop
    raise exception 'Existing property_documents visibility constraint "%" requires manual review before Stage 6: %', existing_check.conname, existing_check.definition;
  end loop;
end;
$$;

alter table public.property_documents alter column visibility set default 'PRIVATE';
alter table public.property_documents alter column visibility set not null;
alter table public.property_documents
  add constraint propvault_property_documents_visibility_check
  check (visibility in ('PRIVATE', 'PUBLIC'));

-- Media metadata writes are performed only by the authenticated server route.
-- Keep reads available under the existing row policies, but prevent a browser
-- client from creating paths or deleting records independently of Storage.
revoke insert, update, delete on table public.property_images from anon, authenticated;
revoke insert, update, delete on table public.property_documents from anon, authenticated;
grant select on table public.property_images, public.property_documents to anon, authenticated;
grant insert, update, delete on table public.property_images, public.property_documents to service_role;

-- Image policies are permissive and combine with OR. Inspect every existing
-- client-facing policy and stop if one is not a known Stage 2 policy.
do $$
declare
  existing_policy record;
begin
  for existing_policy in
    select policyname, cmd, roles, qual, with_check
    from pg_policies
    where schemaname = 'public'
      and tablename = 'property_images'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  loop
    if existing_policy.policyname not in (
      'Anyone can view images for published properties',
      'Agents can view their own property images',
      'Agents can add images to their properties',
      'Agents can update their property images',
      'Agents can delete their property images'
    ) then
      raise exception 'Unrecognized client-facing property_images policy "%"; inspect and reconcile manually.', existing_policy.policyname;
    end if;
    if existing_policy.policyname = 'Anyone can view images for published properties'
      and (existing_policy.cmd <> 'SELECT' or existing_policy.qual is null
        or existing_policy.qual not ilike '%is_public_property%'
        or not (existing_policy.roles @> array['anon'::name, 'authenticated'::name] and cardinality(existing_policy.roles) = 2)) then
      raise exception 'Existing public property_images policy has an unexpected command or role.';
    end if;
    if existing_policy.policyname = 'Agents can view their own property images'
      and (existing_policy.cmd <> 'SELECT' or existing_policy.qual is null
        or existing_policy.qual not ilike '%is_property_agent%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'Existing property image owner policy has an unexpected predicate or role.';
    end if;
    if existing_policy.policyname = 'Agents can add images to their properties'
      and (existing_policy.cmd <> 'INSERT' or existing_policy.with_check is null
        or existing_policy.with_check not ilike '%is_property_agent%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'Existing property image insert policy has an unexpected command or role.';
    end if;
    if existing_policy.policyname = 'Agents can update their property images'
      and (existing_policy.cmd <> 'UPDATE' or existing_policy.qual is null or existing_policy.with_check is null
        or existing_policy.qual not ilike '%is_property_agent%' or existing_policy.with_check not ilike '%is_property_agent%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'Existing property image update policy has an unexpected command or role.';
    end if;
    if existing_policy.policyname = 'Agents can delete their property images'
      and (existing_policy.cmd <> 'DELETE' or existing_policy.qual is null
        or existing_policy.qual not ilike '%is_property_agent%'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'Existing property image delete policy has an unexpected command or role.';
    end if;
  end loop;
end;
$$;

drop policy if exists "Agents can add images to their properties" on public.property_images;
drop policy if exists "Agents can update their property images" on public.property_images;
drop policy if exists "Agents can delete their property images" on public.property_images;
drop policy if exists "Agents can view their own property images" on public.property_images;
create policy "Agents can view their own property images"
on public.property_images
for select to authenticated
using ((select private.is_property_agent(property_id)));

create table if not exists public.property_media_cleanup_queue (
  id uuid primary key default gen_random_uuid(),
  property_id uuid references public.properties(id) on delete set null,
  agent_id uuid references public.agent_profiles(id) on delete set null,
  bucket_id text not null check (bucket_id in ('property-images', 'property-documents')),
  storage_path text not null,
  reason text not null,
  created_at timestamptz not null default now(),
  unique (bucket_id, storage_path)
);

alter table public.property_media_cleanup_queue enable row level security;
revoke all on table public.property_media_cleanup_queue from public, anon, authenticated;
grant select, insert, delete on table public.property_media_cleanup_queue to authenticated;

drop policy if exists "Agents can view own property media cleanup" on public.property_media_cleanup_queue;
create policy "Agents can view own property media cleanup"
on public.property_media_cleanup_queue
for select to authenticated
using (agent_id is not null and (select private.is_agent_owner(agent_id)));

drop policy if exists "Agents can record own property media cleanup" on public.property_media_cleanup_queue;
create policy "Agents can record own property media cleanup"
on public.property_media_cleanup_queue
for insert to authenticated
with check (
  agent_id is not null
  and property_id is not null
  and (select private.is_agent_owner(agent_id))
  and exists (
    select 1 from public.properties p
    where p.id = property_id
      and p.agent_id = agent_id
      and split_part(storage_path, '/', 1) = agent_id::text
      and split_part(storage_path, '/', 2) = property_id::text
  )
);

drop policy if exists "Agents can clear own property media cleanup" on public.property_media_cleanup_queue;
create policy "Agents can clear own property media cleanup"
on public.property_media_cleanup_queue
for delete to authenticated
using (agent_id is not null and (select private.is_agent_owner(agent_id)));

do $$
declare
  image_bucket record;
  document_bucket record;
begin
  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values
    ('property-images', 'property-images', false, 8388608, array['image/jpeg', 'image/png', 'image/webp']),
    ('property-documents', 'property-documents', false, 15728640, array['application/pdf'])
  on conflict (id) do nothing;

  select id, public, file_size_limit, allowed_mime_types into image_bucket
    from storage.buckets where id = 'property-images';
  select id, public, file_size_limit, allowed_mime_types into document_bucket
    from storage.buckets where id = 'property-documents';

  if image_bucket.public is distinct from false
    or image_bucket.file_size_limit is distinct from 8388608
    or image_bucket.allowed_mime_types is distinct from array['image/jpeg', 'image/png', 'image/webp']::text[] then
    raise exception 'Existing property-images bucket configuration differs from the required private image settings; reconcile it manually.';
  end if;

  if document_bucket.public is distinct from false
    or document_bucket.file_size_limit is distinct from 15728640
    or document_bucket.allowed_mime_types is distinct from array['application/pdf']::text[] then
    raise exception 'Existing property-documents bucket configuration differs from the required private PDF settings; reconcile it manually.';
  end if;
end;
$$;

-- Keep the database row's storage path tied to the path namespace of its property.
create or replace function private.validate_property_image_storage_path()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  property_agent_id uuid;
begin
  select p.agent_id into property_agent_id
  from public.properties p
  where p.id = new.property_id;

  if property_agent_id is null
    or new.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
    or split_part(new.storage_path, '/', 1) <> property_agent_id::text
    or split_part(new.storage_path, '/', 2) <> new.property_id::text then
    raise exception 'Property image storage path must use its owning agent/property UUIDs and an image extension.';
  end if;
  return new;
end;
$$;

create or replace function private.validate_property_document_storage_path()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  property_agent_id uuid;
begin
  select p.agent_id into property_agent_id
  from public.properties p
  where p.id = new.property_id;

  if property_agent_id is null
    or new.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
    or split_part(new.storage_path, '/', 1) <> property_agent_id::text
    or split_part(new.storage_path, '/', 2) <> new.property_id::text then
    raise exception 'Property document storage path must use its owning agent/property UUIDs and a PDF extension.';
  end if;
  return new;
end;
$$;

-- Do not silently make legacy files inaccessible when stricter Storage policies
-- are installed. Reconcile invalid existing metadata paths before migration.
do $$
begin
  if exists (
    select 1
    from public.property_images pi
    join public.properties p on p.id = pi.property_id
    where p.agent_id is null
      or pi.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      or split_part(pi.storage_path, '/', 1) <> p.agent_id::text
      or split_part(pi.storage_path, '/', 2) <> p.id::text
  ) then
    raise exception 'Existing property image metadata contains an invalid or mismatched storage path; reconcile it before applying Stage 6.';
  end if;

  if exists (
    select 1
    from public.property_documents pd
    join public.properties p on p.id = pd.property_id
    where p.agent_id is null
      or pd.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      or split_part(pd.storage_path, '/', 1) <> p.agent_id::text
      or split_part(pd.storage_path, '/', 2) <> p.id::text
  ) then
    raise exception 'Existing property document metadata contains an invalid or mismatched storage path; reconcile it before applying Stage 6.';
  end if;
end;
$$;

drop trigger if exists propvault_validate_property_image_storage_path on public.property_images;
create trigger propvault_validate_property_image_storage_path
before insert or update of property_id, storage_path on public.property_images
for each row execute function private.validate_property_image_storage_path();

drop trigger if exists propvault_validate_property_document_storage_path on public.property_documents;
create trigger propvault_validate_property_document_storage_path
before insert or update of property_id, storage_path on public.property_documents
for each row execute function private.validate_property_document_storage_path();

revoke all on function private.validate_property_image_storage_path() from public;
revoke all on function private.validate_property_document_storage_path() from public;
grant execute on function private.validate_property_image_storage_path() to authenticated;
grant execute on function private.validate_property_document_storage_path() to authenticated;

-- Deleting metadata through the legacy owner RLS policy enqueues the exact object
-- for reconciliation. The application clears this marker after successful removal.
create or replace function private.enqueue_deleted_property_media()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  owning_agent_id uuid;
  target_bucket text;
begin
  select p.agent_id into owning_agent_id
  from public.properties p
  where p.id = old.property_id;

  if tg_table_name = 'property_images' then
    target_bucket := 'property-images';
  else
    target_bucket := 'property-documents';
  end if;

  -- Cascaded metadata deletes happen after the property row is gone. Keep a
  -- cleanup record without a property FK in that case so the exact object can
  -- still be reconciled manually. The namespace was validated on row creation.
  if owning_agent_id is null then
    owning_agent_id := split_part(old.storage_path, '/', 1)::uuid;
  end if;

  if owning_agent_id is not null
    and not exists (select 1 from public.agent_profiles ap where ap.id = owning_agent_id) then
    owning_agent_id := null;
  end if;

  insert into public.property_media_cleanup_queue (property_id, agent_id, bucket_id, storage_path, reason)
  values (
    case when pg_trigger_depth() > 1 then null else old.property_id end,
    owning_agent_id,
    target_bucket,
    old.storage_path,
    case when pg_trigger_depth() > 1 then 'PROPERTY_CASCADE' else 'MEDIA_ROW_DELETED' end
  )
  on conflict (bucket_id, storage_path) do nothing;
  return old;
end;
$$;

drop trigger if exists propvault_enqueue_deleted_property_image on public.property_images;
create trigger propvault_enqueue_deleted_property_image
before delete on public.property_images
for each row execute function private.enqueue_deleted_property_media();

drop trigger if exists propvault_enqueue_deleted_property_document on public.property_documents;
create trigger propvault_enqueue_deleted_property_document
before delete on public.property_documents
for each row execute function private.enqueue_deleted_property_media();

revoke all on function private.enqueue_deleted_property_media() from public;
grant execute on function private.enqueue_deleted_property_media() to authenticated;

-- Replace only known legacy policies. Any unknown client-facing policy is a stop
-- condition because Storage policies are permissive and combine with OR.
do $$
declare
  existing_policy record;
  policy_expression text;
begin
  for existing_policy in
    select policyname, cmd, roles, qual
    from pg_policies
    where schemaname = 'public'
      and tablename = 'property_documents'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  loop
    if existing_policy.policyname not in (
      'Anyone can view document metadata for verified properties',
      'Anyone can view explicitly public documents for verified properties',
      'Agents can manage property documents',
      'Agents can view their own property documents'
    ) then
      raise exception 'Unrecognized client-facing property_documents policy "%"; inspect and reconcile manually.', existing_policy.policyname;
    end if;
    if existing_policy.policyname in ('Agents can manage property documents', 'Agents can view their own property documents')
      and (existing_policy.cmd not in ('ALL', 'SELECT') or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)) then
      raise exception 'Existing property_documents owner policy has an unexpected command or role.';
    end if;
    if existing_policy.policyname in ('Agents can manage property documents', 'Agents can view their own property documents')
      and (existing_policy.qual is null or existing_policy.qual not ilike '%is_property_agent%') then
      raise exception 'Existing property_documents owner policy has no owner predicate.';
    end if;
    if existing_policy.policyname = 'Anyone can view explicitly public documents for verified properties'
      and (existing_policy.qual is null or existing_policy.qual not ilike '%visibility%PUBLIC%'
        or existing_policy.qual not ilike '%is_public_property%'
        or existing_policy.qual not ilike '%has_verified_disclosure%') then
      raise exception 'Existing public property_documents policy has an unexpected predicate.';
    end if;
    if existing_policy.policyname not in ('Agents can manage property documents', 'Agents can view their own property documents')
      and (existing_policy.cmd <> 'SELECT'
        or existing_policy.qual is null
        or existing_policy.qual not ilike '%is_public_property%'
        or existing_policy.qual not ilike '%has_verified_disclosure%'
        or not (existing_policy.roles @> array['anon'::name, 'authenticated'::name] and cardinality(existing_policy.roles) = 2)) then
      raise exception 'Existing property_documents public policy has an unexpected command or expression.';
    end if;
  end loop;
end;
$$;

drop policy if exists "Anyone can view document metadata for verified properties" on public.property_documents;
drop policy if exists "Anyone can view explicitly public documents for verified properties" on public.property_documents;
drop policy if exists "Agents can manage property documents" on public.property_documents;
create policy "Agents can view their own property documents"
on public.property_documents
for select to authenticated
using ((select private.is_property_agent(property_id)));
create policy "Anyone can view explicitly public documents for verified properties"
on public.property_documents
for select to anon, authenticated
using (
  visibility = 'PUBLIC'
  and (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

do $$
declare
  existing_policy record;
  known_names text[] := array[
    'Propvault verified agents can view their media objects',
    'Propvault verified agents can upload their media objects',
    'Propvault verified agents can remove their media objects',
    'Propvault verified property agents can view their media objects',
    'Propvault verified property agents can upload their media objects',
    'Propvault verified property agents can remove their media objects',
    'Propvault anyone can view images for published properties',
    'Propvault anyone can view public documents for verified properties',
    'Propvault agents can view property images',
    'Propvault agents can upload property images',
    'Propvault agents can remove property images',
    'Propvault agents can view property documents',
    'Propvault agents can upload property documents',
    'Propvault agents can remove property documents',
    'Propvault public images for published properties',
    'Propvault public documents for verified properties'
  ];
  required_tokens text[];
  policy_expression text;
begin
  for existing_policy in
    select policyname, cmd, roles, qual, with_check
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
  loop
    if existing_policy.policyname not like 'Propvault %'
      or not (existing_policy.policyname = any (known_names)) then
      raise exception 'Unrecognized client-facing storage.objects policy "%"; inspect and merge manually.', existing_policy.policyname;
    end if;

    policy_expression := coalesce(existing_policy.with_check, existing_policy.qual);
    if policy_expression is null or lower(policy_expression) like '%true%' then
      raise exception 'Existing Propvault policy "%" has an unsafe/unrecognized expression; inspect and reconcile manually.', existing_policy.policyname;
    end if;

    if existing_policy.policyname ilike '%images%'
      and (existing_policy.policyname ilike '%public%' or existing_policy.policyname ilike '%published%') then
      required_tokens := array['property_images', 'storage_path', 'is_public_property'];
    elsif existing_policy.policyname ilike '%documents%' and existing_policy.policyname ilike '%public%' then
      required_tokens := array['property_documents', 'storage_path', 'is_public_property', 'has_verified_disclosure'];
    else
      required_tokens := array['bucket_id', 'split_part', 'is_property_agent', 'is_verified_agent'];
    end if;
    if not (policy_expression ilike all (select '%' || token || '%' from unnest(required_tokens) as token)) then
      raise exception 'Existing Propvault policy "%" does not match the expected Stage 6 policy shape; inspect and reconcile manually.', existing_policy.policyname;
    end if;

    if existing_policy.policyname like '%upload%' then
      if existing_policy.cmd <> 'INSERT'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1)
        or existing_policy.with_check is null then
        raise exception 'Existing Propvault upload policy "%" has an unexpected command or role.', existing_policy.policyname;
      end if;
    elsif existing_policy.policyname like '%public%' or existing_policy.policyname like '%published%' then
      if existing_policy.cmd <> 'SELECT'
        or not (existing_policy.roles @> array['anon'::name, 'authenticated'::name] and cardinality(existing_policy.roles) = 2) then
        raise exception 'Existing Propvault read policy "%" has an unexpected command.', existing_policy.policyname;
      end if;
    elsif existing_policy.policyname like '%view%' then
      if existing_policy.cmd <> 'SELECT'
        or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1) then
        raise exception 'Existing Propvault owner read policy "%" has an unexpected command or role.', existing_policy.policyname;
      end if;
    elsif existing_policy.cmd <> 'DELETE'
      or not (existing_policy.roles @> array['authenticated'::name] and cardinality(existing_policy.roles) = 1) then
      raise exception 'Existing Propvault delete policy "%" has an unexpected command or role.', existing_policy.policyname;
    end if;
  end loop;
end;
$$;

-- Replace only exact, preflighted application-owned policies. Authenticated
-- clients intentionally receive no Storage INSERT, UPDATE, or DELETE policy;
-- the server validates bytes and ownership before privileged Storage writes.
drop policy if exists "Propvault verified property agents can view their media objects" on storage.objects;
drop policy if exists "Propvault verified property agents can upload their media objects" on storage.objects;
drop policy if exists "Propvault verified property agents can remove their media objects" on storage.objects;
drop policy if exists "Propvault anyone can view images for published properties" on storage.objects;
drop policy if exists "Propvault anyone can view public documents for verified properties" on storage.objects;
drop policy if exists "Propvault agents can view property images" on storage.objects;
drop policy if exists "Propvault agents can upload property images" on storage.objects;
drop policy if exists "Propvault agents can remove property images" on storage.objects;
drop policy if exists "Propvault agents can view property documents" on storage.objects;
drop policy if exists "Propvault agents can upload property documents" on storage.objects;
drop policy if exists "Propvault agents can remove property documents" on storage.objects;
drop policy if exists "Propvault public images for published properties" on storage.objects;
drop policy if exists "Propvault public documents for verified properties" on storage.objects;

create policy "Propvault agents can view property images"
on storage.objects for select to authenticated
using (
  bucket_id = 'property-images'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and exists (
    select 1 from public.properties p
    join public.property_images pi on pi.property_id = p.id
    where pi.storage_path = name
      and p.agent_id::text = split_part(name, '/', 1)
      and p.id::text = split_part(name, '/', 2)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault agents can upload property images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'property-images'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and metadata->>'mimetype' in ('image/jpeg', 'image/png', 'image/webp')
  and exists (
    select 1 from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault agents can remove property images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'property-images'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and exists (
    select 1 from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault agents can view property documents"
on storage.objects for select to authenticated
using (
  bucket_id = 'property-documents'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  and exists (
    select 1 from public.properties p
    join public.property_documents pd on pd.property_id = p.id
    where pd.storage_path = name
      and p.agent_id::text = split_part(name, '/', 1)
      and p.id::text = split_part(name, '/', 2)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault agents can upload property documents"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'property-documents'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  and metadata->>'mimetype' = 'application/pdf'
  and exists (
    select 1 from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault agents can remove property documents"
on storage.objects for delete to authenticated
using (
  bucket_id = 'property-documents'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  and exists (
    select 1 from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault public images for published properties"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'property-images'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  and exists (
    select 1 from public.properties p
    join public.property_images pi on pi.property_id = p.id
    where pi.storage_path = name
      and p.agent_id::text = split_part(name, '/', 1)
      and p.id::text = split_part(name, '/', 2)
      and (select private.is_public_property(p.id))
  )
);

create policy "Propvault public documents for verified properties"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'property-documents'
  and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  and exists (
    select 1 from public.properties p
    join public.property_documents pd on pd.property_id = p.id
    where pd.storage_path = name
      and pd.visibility = 'PUBLIC'
      and p.agent_id::text = split_part(name, '/', 1)
      and p.id::text = split_part(name, '/', 2)
      and (select private.is_public_property(p.id))
      and (select private.has_verified_disclosure(p.id))
  )
);

-- Retire the legacy direct-write policies after replacing known policy names.
-- Keep this after all definitions so the committed policy set contains only
-- read policies for authenticated users; the server route performs writes.
drop policy if exists "Propvault agents can upload property images" on storage.objects;
drop policy if exists "Propvault agents can remove property images" on storage.objects;
drop policy if exists "Propvault agents can upload property documents" on storage.objects;
drop policy if exists "Propvault agents can remove property documents" on storage.objects;
