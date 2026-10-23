-- Private property media storage. Existing buckets are never overwritten.
-- Reconcile any bucket configuration mismatch manually before applying.

alter table public.property_documents
  add column if not exists visibility text not null default 'PRIVATE'
  check (visibility in ('PRIVATE', 'PUBLIC'));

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

drop policy if exists "Anyone can view document metadata for verified properties"
  on public.property_documents;

create policy "Anyone can view explicitly public documents for verified properties"
on public.property_documents
for select
to anon, authenticated
using (
  visibility = 'PUBLIC'
  and (select private.is_public_property(property_id))
  and (select private.has_verified_disclosure(property_id))
);

-- Storage policies are permissive by default. Refuse to layer these rules over
-- pre-existing client-facing object policies whose scope has not been reviewed.
do $$
begin
  if exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
      and policyname not like 'Propvault %'
  ) then
    raise exception 'Review existing client-facing storage.objects policies and merge the Propvault rules manually before applying this migration.';
  end if;
end;
$$;

-- Keep storage object names bound to the owning agent/property and a UUID object key.
-- Expected object name: <agent uuid>/<property uuid>/<random uuid>.<extension>
create policy "Propvault verified agents can view their media objects"
on storage.objects
for select
to authenticated
using (
  bucket_id in ('property-images', 'property-documents')
  and name ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp|pdf)$'
  and exists (
    select 1
    from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault verified agents can upload their media objects"
on storage.objects
for insert
to authenticated
with check (
  bucket_id in ('property-images', 'property-documents')
  and name ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp|pdf)$'
  and exists (
    select 1
    from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault verified agents can remove their media objects"
on storage.objects
for delete
to authenticated
using (
  bucket_id in ('property-images', 'property-documents')
  and name ~* '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp|pdf)$'
  and exists (
    select 1
    from public.properties p
    where p.id::text = split_part(name, '/', 2)
      and p.agent_id::text = split_part(name, '/', 1)
      and (select private.is_property_agent(p.id))
      and (select private.is_verified_agent(p.agent_id))
  )
);

create policy "Propvault anyone can view images for published properties"
on storage.objects
for select
to anon, authenticated
using (
  bucket_id = 'property-images'
  and exists (
    select 1
    from public.property_images pi
    where pi.storage_path = name
      and (select private.is_public_property(pi.property_id))
  )
);

create policy "Propvault anyone can view public documents for verified properties"
on storage.objects
for select
to anon, authenticated
using (
  bucket_id = 'property-documents'
  and exists (
    select 1
    from public.property_documents pd
    where pd.storage_path = name
      and pd.visibility = 'PUBLIC'
      and (select private.is_public_property(pd.property_id))
      and (select private.has_verified_disclosure(pd.property_id))
  )
);
