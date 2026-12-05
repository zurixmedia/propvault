-- =============================================================================
-- PROPVAULT: migration fingerprint (READ-ONLY, single result set)
-- Run in the Supabase SQL Editor of the PRODUCTION project "Propvault"
-- (never "propvault-dev"). It reads catalogs only: no writes, no DDL, no data rows.
--
-- Output: one row per check, with ok = true/false and a detail column.
-- Read the result per migration. A migration is "fully present" only when every
-- one of its rows is true. A mix of true and false means "partly applied or
-- changed by hand": stop and inspect, do not re-run that migration blindly.
--
-- Note: the "no client-facing storage.objects ... policy" checks under 0005 are true
-- trivially before 0005 is applied; read them together with the positive 0005 rows.
--
-- Limits: this proves the named objects exist with the expected shape. It does
-- not prove every function body or policy expression matches the migration text.
-- =============================================================================
select migration, check_name, ok, detail
from (

  -- ---------------------------------------------------------------- 0001
  select '0001' as migration, 'public base tables present (expect 12)' as check_name,
         count(*) = 12 as ok, count(*)::text as detail
  from information_schema.tables
  where table_schema = 'public' and table_type = 'BASE TABLE'
    and table_name in ('profiles','agent_profiles','agent_verifications','properties',
      'property_images','property_disclosures','structural_reports','property_issues',
      'builder_records','occupancy_records','property_documents','rental_details')

  union all
  select '0001', 'enum public.' || x.name || ' has expected labels',
         coalesce((select array_agg(e.enumlabel::text order by e.enumsortorder)
                   from pg_enum e where e.enumtypid = t.oid) = x.vals, false),
         coalesce((select array_agg(e.enumlabel::text order by e.enumsortorder)::text
                   from pg_enum e where e.enumtypid = t.oid), 'type missing')
  from (values
    ('listing_type',        array['SALE','RENT','BOTH']),
    ('property_status',     array['DRAFT','PUBLISHED','ARCHIVED']),
    ('disclosure_status',   array['DRAFT','SUBMITTED','VERIFIED','REJECTED']),
    ('issue_severity',      array['LOW','MEDIUM','HIGH','CRITICAL']),
    ('verification_status', array['PENDING','VERIFIED','REJECTED'])
  ) as x(name, vals)
  left join pg_type t
    on t.typname = x.name and t.typnamespace = 'public'::regnamespace

  -- ---------------------------------------------------------------- 0002
  union all
  select '0002', 'agent_profiles has display_name and avatar_url',
         count(*) = 2, count(*)::text
  from information_schema.columns
  where table_schema = 'public' and table_name = 'agent_profiles'
    and column_name in ('display_name', 'avatar_url')

  -- ---------------------------------------------------------------- 0003
  union all
  select '0003', 'schema private exists',
         exists (select 1 from pg_namespace where nspname = 'private'), ''

  union all
  select '0003', 'six private helper functions, security definer, empty search_path',
         count(*) = 6, count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'private' and p.prosecdef
    and p.proconfig @> array['search_path=""']
    and p.proname in ('is_agent_owner','is_property_agent','is_verified_agent',
      'is_public_property','has_verified_disclosure','can_publish_property')

  union all
  select '0003', 'RLS enabled on the 12 application tables',
         count(*) = 12, count(*)::text
  from pg_class c
  where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and c.relrowsecurity
    and c.relname in ('profiles','agent_profiles','agent_verifications','properties',
      'property_images','property_disclosures','structural_reports','property_issues',
      'builder_records','occupancy_records','property_documents','rental_details')

  union all
  select '0003', '20 policies that survive to 0007 are present (by exact table + name)',
         count(*) = 20, count(*)::text
  from pg_policies pp
  join (values
    ('profiles','Users can view their own profile'),
    ('profiles','Users can create their own profile'),
    ('profiles','Users can update their own profile'),
    ('agent_profiles','Anyone can view verified agent profiles'),
    ('agent_profiles','Agents can view their own profile'),
    ('agent_profiles','Users can create their own agent profile'),
    ('agent_profiles','Agents can update their own profile'),
    ('agent_verifications','Agents can view their own verification'),
    ('properties','Anyone can view published properties'),
    ('properties','Agents can view their own properties'),
    ('property_images','Anyone can view images for published properties'),
    ('property_disclosures','Anyone can view verified disclosures for published properties'),
    ('property_disclosures','Agents can view their own disclosures'),
    ('structural_reports','Anyone can view structural reports for verified properties'),
    ('structural_reports','Agents can view their structural reports'),
    ('property_issues','Anyone can view issues for verified properties'),
    ('builder_records','Anyone can view builder records for verified properties'),
    ('builder_records','Agents can view builder records'),
    ('occupancy_records','Anyone can view occupancy records for verified properties'),
    ('rental_details','Anyone can view rental details for verified properties')
  ) as e(tbl, pol) on e.tbl = pp.tablename and e.pol = pp.policyname
  where pp.schemaname = 'public'

  union all
  select '0003', 'index agent_verifications_agent_created_idx exists',
         exists (select 1 from pg_indexes
                 where schemaname = 'public'
                   and indexname = 'agent_verifications_agent_created_idx'), ''

  -- ---------------------------------------------------------------- 0004
  union all
  select '0004', 'function public.handle_new_user exists (security definer)',
         exists (select 1 from pg_proc p
                 where p.pronamespace = 'public'::regnamespace
                   and p.proname = 'handle_new_user' and p.prosecdef), ''

  union all
  select '0004', 'trigger on_auth_user_created exists on auth.users',
         exists (select 1 from pg_trigger t
                 where t.tgname = 'on_auth_user_created'
                   and t.tgrelid = 'auth.users'::regclass and not t.tgisinternal), ''

  -- ---------------------------------------------------------------- 0005
  union all
  select '0005', 'property_documents.visibility is text, not null, default PRIVATE',
         count(*) = 1, coalesce(max(column_default), 'column missing')
  from information_schema.columns
  where table_schema = 'public' and table_name = 'property_documents'
    and column_name = 'visibility' and data_type = 'text'
    and is_nullable = 'NO' and column_default like '''PRIVATE''%'

  union all
  select '0005', 'visibility check constraint has the expected definition',
         coalesce(max(pg_get_constraintdef(oid)) =
           'CHECK ((visibility = ANY (ARRAY[''PRIVATE''::text, ''PUBLIC''::text])))', false),
         coalesce(max(pg_get_constraintdef(oid)), 'constraint missing')
  from pg_constraint
  where conrelid = 'public.property_documents'::regclass
    and conname = 'propvault_property_documents_visibility_check'

  union all
  select '0005', 'property_media_cleanup_queue exists with RLS on',
         exists (select 1 from pg_class c
                 where c.relnamespace = 'public'::regnamespace
                   and c.relname = 'property_media_cleanup_queue'
                   and c.relkind = 'r' and c.relrowsecurity), ''

  union all
  select '0005', 'bucket ' || x.id || ' is private with expected size and MIME limits',
         coalesce(b.public is false and b.file_size_limit = x.size_limit
                  and b.allowed_mime_types = x.mimes, false),
         coalesce('public=' || b.public || ', size=' || coalesce(b.file_size_limit::text, 'null')
                  || ', mime=' || coalesce(b.allowed_mime_types::text, 'null'), 'bucket missing')
  from (values
    ('property-images',    8388608,  array['image/jpeg','image/png','image/webp']),
    ('property-documents', 15728640, array['application/pdf'])
  ) as x(id, size_limit, mimes)
  left join storage.buckets b on b.id = x.id

  union all
  select '0005', 'four storage-path / media-queue triggers exist',
         count(*) = 4, count(*)::text
  from pg_trigger t
  where not t.tgisinternal and t.tgname in (
    'propvault_validate_property_image_storage_path',
    'propvault_validate_property_document_storage_path',
    'propvault_enqueue_deleted_property_image',
    'propvault_enqueue_deleted_property_document')

  union all
  select '0005', 'three private media functions exist',
         count(*) = 3, count(*)::text
  from pg_proc p
  where p.pronamespace = 'private'::regnamespace
    and p.proname in ('validate_property_image_storage_path',
      'validate_property_document_storage_path', 'enqueue_deleted_property_media')

  union all
  select '0005', 'four final read-only storage.objects policies present',
         count(*) = 4, string_agg(policyname, ' | ' order by policyname)
  from pg_policies
  where schemaname = 'storage' and tablename = 'objects'
    and policyname in (
      'Propvault agents can view property images',
      'Propvault agents can view property documents',
      'Propvault public images for published properties',
      'Propvault public documents for verified properties')

  union all
  select '0005', 'no client-facing storage.objects write policy (INSERT/UPDATE/DELETE/ALL)',
         count(*) = 0, coalesce(string_agg(policyname, ' | '), 'none')
  from pg_policies
  where schemaname = 'storage' and tablename = 'objects'
    and cmd <> 'SELECT'
    and roles && array['anon'::name, 'authenticated'::name, 'public'::name]

  union all
  select '0005', 'no other client-facing storage.objects policy outside the four above',
         count(*) = 0, coalesce(string_agg(policyname, ' | '), 'none')
  from pg_policies
  where schemaname = 'storage' and tablename = 'objects'
    and roles && array['anon'::name, 'authenticated'::name, 'public'::name]
    and policyname not in (
      'Propvault agents can view property images',
      'Propvault agents can view property documents',
      'Propvault public images for published properties',
      'Propvault public documents for verified properties')

  union all
  select '0005', 'public.property_documents public-read policy exists (name is truncated to 63 bytes)',
         count(*) = 1, coalesce(max(policyname), 'missing')
  from pg_policies
  where schemaname = 'public' and tablename = 'property_documents'
    and policyname like 'Anyone can view explicitly public documents%'

  union all
  select '0005', 'authenticated has no INSERT/UPDATE/DELETE on property_images or property_documents',
         not (has_table_privilege('authenticated', 'public.property_images', 'INSERT')
           or has_table_privilege('authenticated', 'public.property_images', 'UPDATE')
           or has_table_privilege('authenticated', 'public.property_images', 'DELETE')
           or has_table_privilege('authenticated', 'public.property_documents', 'INSERT')
           or has_table_privilege('authenticated', 'public.property_documents', 'UPDATE')
           or has_table_privilege('authenticated', 'public.property_documents', 'DELETE')), ''

  -- ---------------------------------------------------------------- 0006
  union all
  select '0006', 'three properties write policies use is_verified_agent',
         count(*) = 3, count(*)::text
  from pg_policies
  where schemaname = 'public' and tablename = 'properties'
    and policyname in ('Agents can create draft properties',
      'Agents can update their own properties',
      'Agents can delete non-published properties')
    and cmd in ('INSERT', 'UPDATE', 'DELETE')
    and (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ilike '%is_verified_agent%'

  -- ---------------------------------------------------------------- 0007
  union all
  select '0007', 'three new tables exist (application, admin memberships, decisions)',
         count(*) = 3, count(*)::text
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where c.relkind = 'r' and (n.nspname, c.relname) in (
    ('public', 'agent_verification_applications'),
    ('private', 'propvault_admin_memberships'),
    ('private', 'agent_verification_decisions'))

  union all
  select '0007', 'seven functions exist (5 public, 2 private)',
         count(*) = 7, count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where (n.nspname, p.proname) in (
    ('public', 'is_current_user_propvault_admin'),
    ('public', 'submit_agent_verification_application'),
    ('public', 'admin_list_pending_agent_applications'),
    ('public', 'admin_get_agent_application'),
    ('public', 'admin_review_agent_application'),
    ('private', 'is_propvault_admin'),
    ('private', 'prevent_agent_verification_decision_mutation'))

  union all
  select '0007', 'append-only trigger on private.agent_verification_decisions',
         exists (select 1 from pg_trigger t
                 where t.tgname = 'agent_verification_decisions_append_only'
                   and not t.tgisinternal), ''

  union all
  select '0007', 'owner read policy on agent_verification_applications',
         exists (select 1 from pg_policies
                 where schemaname = 'public' and tablename = 'agent_verification_applications'
                   and policyname = 'Agents can view their own verification applications'), ''

  union all
  select '0007', 'all 12 related-table write policies use is_verified_agent',
         count(*) = 12, count(*)::text
  from pg_policies pp
  join (values
    ('property_disclosures','Agents can create draft disclosures'),
    ('property_disclosures','Agents can update unverified disclosures'),
    ('property_disclosures','Agents can delete draft disclosures'),
    ('structural_reports','Agents can create structural reports'),
    ('structural_reports','Agents can update structural reports'),
    ('structural_reports','Agents can delete structural reports'),
    ('property_issues','Agents can manage issues on their properties'),
    ('builder_records','Agents can create builder records'),
    ('builder_records','Agents can update builder records'),
    ('builder_records','Agents can delete builder records'),
    ('occupancy_records','Agents can manage occupancy records'),
    ('rental_details','Agents can manage rental details')
  ) as e(tbl, pol) on e.tbl = pp.tablename and e.pol = pp.policyname
  where pp.schemaname = 'public'
    and (coalesce(pp.qual, '') || ' ' || coalesce(pp.with_check, '')) ilike '%is_verified_agent%'

  union all
  select '0007', 'agent_profiles.license_number not readable by anon or authenticated',
         not (has_column_privilege('anon', 'public.agent_profiles', 'license_number', 'SELECT')
           or has_column_privilege('authenticated', 'public.agent_profiles', 'license_number', 'SELECT')), ''

  union all
  select '0007', 'admin RPCs: authenticated may execute, anon may not',
         count(*) = 4
           and bool_and(has_function_privilege('authenticated', p.oid, 'EXECUTE'))
           and not bool_or(has_function_privilege('anon', p.oid, 'EXECUTE')),
         count(*)::text || ' functions found'
  from pg_proc p
  where p.pronamespace = 'public'::regnamespace
    and p.proname in ('submit_agent_verification_application',
      'admin_list_pending_agent_applications', 'admin_get_agent_application',
      'admin_review_agent_application')

) checks
order by migration, check_name;
