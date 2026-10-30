-- =============================================================================
-- PROPVault — Production Database State Audit
-- Stage 2: Read-Only Schema & Data Inventory
-- =============================================================================
--
-- TARGET:  Supabase project "Propvault" (production)
-- SAFETY:  READ-ONLY. Contains zero write operations.
--          No CREATE, ALTER, DROP, TRUNCATE, INSERT, UPDATE, or DELETE.
-- PURPOSE: Determine the exact migration state of the production database
--          before planning any schema reconciliation.
--
-- HOW TO RUN:
--   Paste each section individually into the Supabase SQL Editor (production),
--   OR run all at once. Each section is labelled and self-contained.
--   Results are safe to copy and share (no secrets are selected).
--
-- =============================================================================


-- =============================================================================
-- SECTION 1 — MIGRATION HISTORY
-- =============================================================================
-- Checks whether Supabase's migration-history table exists and, if so,
-- what versions are recorded.  Does NOT create the table if absent.
-- =============================================================================

-- 1a. Does the migration-history table exist?
SELECT
  'supabase_migrations.schema_migrations' AS object_name,
  CASE
    WHEN EXISTS (
      SELECT 1
      FROM information_schema.tables
      WHERE table_schema = 'supabase_migrations'
        AND table_name   = 'schema_migrations'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS status;


-- 1b. If it exists, retrieve recorded migration versions.
--     Returns an empty result if the table is absent (no error).
SELECT
  version,
  name,
  statements,
  encoded_checksum
FROM supabase_migrations.schema_migrations
ORDER BY version
-- This query errors gracefully if the schema/table does not exist;
-- run 1a first to determine whether to run 1b.
;


-- =============================================================================
-- SECTION 2 — SCHEMA INVENTORY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 2a. All tables in relevant schemas
-- ---------------------------------------------------------------------------
-- Expected after all 7 migrations:
--   public : profiles, agent_profiles, agent_verifications, properties,
--            property_images, property_disclosures, structural_reports,
--            property_issues, builder_records, occupancy_records,
--            property_documents, rental_details,
--            property_media_cleanup_queue,        ← added by 0005
--            agent_verification_applications      ← added by 0007
--   private: propvault_admin_memberships,         ← added by 0007
--            agent_verification_decisions         ← added by 0007
-- ---------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  table_type
FROM information_schema.tables
WHERE table_schema IN ('public', 'private', 'auth', 'storage')
  AND table_type IN ('BASE TABLE', 'VIEW')
ORDER BY table_schema, table_name;


-- ---------------------------------------------------------------------------
-- 2b. Columns for every table in public and private schemas
-- ---------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  column_name,
  ordinal_position,
  column_default,
  is_nullable,
  data_type,
  character_maximum_length,
  udt_name
FROM information_schema.columns
WHERE table_schema IN ('public', 'private')
ORDER BY table_schema, table_name, ordinal_position;


-- ---------------------------------------------------------------------------
-- 2c. Enum types and their values
-- ---------------------------------------------------------------------------
-- Expected: listing_type, property_status, disclosure_status,
--           issue_severity, verification_status  (all from 0001)
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                        AS schema_name,
  t.typname                        AS enum_name,
  array_agg(e.enumlabel ORDER BY e.enumsortorder) AS enum_values
FROM pg_type        t
JOIN pg_enum        e ON e.enumtypid = t.oid
JOIN pg_catalog.pg_namespace n ON n.oid = t.typnamespace
WHERE n.nspname IN ('public', 'private')
GROUP BY n.nspname, t.typname
ORDER BY n.nspname, t.typname;


-- ---------------------------------------------------------------------------
-- 2d. Foreign key constraints
-- ---------------------------------------------------------------------------
SELECT
  tc.table_schema,
  tc.table_name,
  tc.constraint_name,
  kcu.column_name,
  ccu.table_schema  AS foreign_table_schema,
  ccu.table_name    AS foreign_table_name,
  ccu.column_name   AS foreign_column_name,
  rc.delete_rule,
  rc.update_rule
FROM information_schema.table_constraints    tc
JOIN information_schema.key_column_usage     kcu ON kcu.constraint_name = tc.constraint_name
                                                 AND kcu.table_schema    = tc.table_schema
JOIN information_schema.referential_constraints rc ON rc.constraint_name = tc.constraint_name
                                                   AND rc.constraint_schema = tc.table_schema
JOIN information_schema.constraint_column_usage ccu ON ccu.constraint_name = rc.unique_constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
  AND tc.table_schema IN ('public', 'private')
ORDER BY tc.table_schema, tc.table_name, tc.constraint_name;


-- ---------------------------------------------------------------------------
-- 2e. Unique constraints
-- ---------------------------------------------------------------------------
SELECT
  tc.table_schema,
  tc.table_name,
  tc.constraint_name,
  string_agg(kcu.column_name, ', ' ORDER BY kcu.ordinal_position) AS columns
FROM information_schema.table_constraints   tc
JOIN information_schema.key_column_usage    kcu ON kcu.constraint_name = tc.constraint_name
                                                AND kcu.table_schema    = tc.table_schema
WHERE tc.constraint_type = 'UNIQUE'
  AND tc.table_schema IN ('public', 'private')
GROUP BY tc.table_schema, tc.table_name, tc.constraint_name
ORDER BY tc.table_schema, tc.table_name;


-- ---------------------------------------------------------------------------
-- 2f. Check constraints
-- ---------------------------------------------------------------------------
SELECT
  tc.table_schema,
  tc.table_name,
  tc.constraint_name,
  cc.check_clause
FROM information_schema.table_constraints tc
JOIN information_schema.check_constraints cc
  ON cc.constraint_name   = tc.constraint_name
 AND cc.constraint_schema = tc.table_schema
WHERE tc.constraint_type = 'CHECK'
  AND tc.table_schema IN ('public', 'private')
ORDER BY tc.table_schema, tc.table_name, tc.constraint_name;


-- ---------------------------------------------------------------------------
-- 2g. Indexes (excluding primary-key and unique-constraint indexes)
-- ---------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  indexname,
  indexdef
FROM pg_indexes
WHERE schemaname IN ('public', 'private')
  AND indexname NOT IN (
    SELECT constraint_name
    FROM information_schema.table_constraints
    WHERE constraint_type IN ('PRIMARY KEY', 'UNIQUE')
      AND table_schema IN ('public', 'private')
  )
ORDER BY schemaname, tablename, indexname;


-- =============================================================================
-- SECTION 3 — FUNCTION INVENTORY
-- =============================================================================
-- Expected functions after all 7 migrations:
--
--   private.*  (from 0003, 0005, 0007):
--     is_agent_owner(uuid)
--     is_property_agent(uuid)
--     is_verified_agent(uuid)
--     is_public_property(uuid)
--     has_verified_disclosure(uuid)
--     can_publish_property(uuid, uuid)
--     validate_property_image_storage_path()     ← 0005
--     validate_property_document_storage_path()  ← 0005
--     enqueue_deleted_property_media()           ← 0005
--     is_propvault_admin()                       ← 0007
--     prevent_agent_verification_decision_mutation() ← 0007
--
--   public.*  (from 0004, 0007):
--     handle_new_user()
--     submit_agent_verification_application      ← 0007
--     admin_list_pending_agent_applications      ← 0007
--     admin_get_agent_application                ← 0007
--     admin_review_agent_application             ← 0007
--     is_current_user_propvault_admin            ← 0007
-- =============================================================================

-- 3a. Function catalogue (names, signatures, security model)
SELECT
  n.nspname                          AS schema_name,
  p.proname                          AS function_name,
  pg_get_function_arguments(p.oid)   AS argument_types,
  pg_get_function_result(p.oid)      AS return_type,
  CASE p.prosecdef WHEN true THEN 'SECURITY DEFINER' ELSE 'SECURITY INVOKER' END
                                     AS security_model,
  p.proconfig                        AS config_settings,
  p.prokind                          AS kind   -- f=function, p=procedure
FROM pg_proc       p
JOIN pg_namespace  n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'private')
  AND p.prokind IN ('f', 'p')
ORDER BY n.nspname, p.proname;


-- 3b. Full source of every private and relevant public function
--     (safe: pg_get_functiondef is read-only)
SELECT
  n.nspname   AS schema_name,
  p.proname   AS function_name,
  pg_get_function_arguments(p.oid) AS argument_types,
  pg_get_functiondef(p.oid)        AS function_source
FROM pg_proc       p
JOIN pg_namespace  n ON n.oid = p.pronamespace
WHERE n.nspname = 'private'
   OR (n.nspname = 'public' AND p.proname IN (
        'handle_new_user',
        'submit_agent_verification_application',
        'admin_list_pending_agent_applications',
        'admin_get_agent_application',
        'admin_review_agent_application',
        'is_current_user_propvault_admin'
      ))
ORDER BY n.nspname, p.proname;


-- =============================================================================
-- SECTION 4 — TRIGGER INVENTORY
-- =============================================================================
-- Expected triggers after all 7 migrations:
--
--   auth.users                    : on_auth_user_created         ← 0004
--   public.property_images        : propvault_validate_property_image_storage_path   ← 0005
--                                   propvault_enqueue_deleted_property_image         ← 0005
--   public.property_documents     : propvault_validate_property_document_storage_path ← 0005
--                                   propvault_enqueue_deleted_property_document       ← 0005
--   private.agent_verification_decisions : prevent_decision_mutation                 ← 0007
-- =============================================================================
SELECT
  t.trigger_schema,
  t.event_object_schema,
  t.event_object_table,
  t.trigger_name,
  t.event_manipulation,
  t.action_timing,
  t.action_orientation,
  t.action_statement
FROM information_schema.triggers t
WHERE t.event_object_schema IN ('public', 'private', 'auth')
   OR t.trigger_schema       IN ('public', 'private', 'auth')
ORDER BY t.event_object_schema, t.event_object_table, t.trigger_name, t.event_manipulation;


-- =============================================================================
-- SECTION 5 — RLS AND PERMISSIONS
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 5a. Which tables have RLS enabled?
-- ---------------------------------------------------------------------------
-- Expected: all 12 original public tables (0003) + property_media_cleanup_queue (0005)
--           + agent_verification_applications (0007)
-- ---------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  rowsecurity   AS rls_enabled,
  forcerowsecurity AS rls_forced
FROM pg_tables
WHERE schemaname IN ('public', 'private')
ORDER BY schemaname, tablename;


-- ---------------------------------------------------------------------------
-- 5b. All RLS policies on public and storage tables
-- ---------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual        AS using_expression,
  with_check  AS with_check_expression
FROM pg_policies
WHERE schemaname IN ('public', 'storage')
ORDER BY schemaname, tablename, policyname;


-- ---------------------------------------------------------------------------
-- 5c. Table-level privileges for anon, authenticated, service_role
-- ---------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.role_table_grants
WHERE table_schema IN ('public', 'private', 'storage')
  AND grantee IN ('anon', 'authenticated', 'service_role')
ORDER BY table_schema, table_name, grantee, privilege_type;


-- ---------------------------------------------------------------------------
-- 5d. Column-level privileges (relevant to 0007 agent_profiles column restriction)
-- ---------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  column_name,
  grantee,
  privilege_type
FROM information_schema.column_privileges
WHERE table_schema IN ('public', 'private')
  AND grantee IN ('anon', 'authenticated', 'service_role')
ORDER BY table_schema, table_name, column_name, grantee, privilege_type;


-- ---------------------------------------------------------------------------
-- 5e. Function-level execution privileges
-- ---------------------------------------------------------------------------
SELECT
  routine_schema,
  routine_name,
  grantee,
  privilege_type
FROM information_schema.role_routine_grants
WHERE routine_schema IN ('public', 'private')
  AND grantee IN ('anon', 'authenticated', 'service_role', 'PUBLIC')
ORDER BY routine_schema, routine_name, grantee;


-- =============================================================================
-- SECTION 6 — STORAGE INVENTORY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 6a. Storage bucket configurations
-- ---------------------------------------------------------------------------
-- Expected:
--   property-images   : public=false, file_size_limit=8388608,
--                       allowed_mime_types=['image/jpeg','image/png','image/webp']
--   property-documents: public=false, file_size_limit=15728640,
--                       allowed_mime_types=['application/pdf']
-- ---------------------------------------------------------------------------
SELECT
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types,
  created_at,
  updated_at
FROM storage.buckets
WHERE id IN ('property-images', 'property-documents')
ORDER BY id;

-- 6b. All storage buckets (to detect unexpected buckets)
SELECT
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types,
  created_at
FROM storage.buckets
ORDER BY id;


-- ---------------------------------------------------------------------------
-- 6c. All storage.objects policies (safety-critical: must match expected set)
-- ---------------------------------------------------------------------------
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual        AS using_expression,
  with_check  AS with_check_expression
FROM pg_policies
WHERE schemaname = 'storage'
  AND tablename  = 'objects'
ORDER BY policyname;


-- ---------------------------------------------------------------------------
-- 6d. Storage object counts per bucket (metadata only, no file content)
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  COUNT(*)                        AS total_objects,
  SUM(metadata->>'size')::bigint  AS total_bytes,
  MIN(created_at)                 AS oldest_object,
  MAX(created_at)                 AS newest_object
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
GROUP BY bucket_id
ORDER BY bucket_id;


-- ---------------------------------------------------------------------------
-- 6e. Sample of storage object paths (no file content; path format validation)
--     Shows first 50 objects per bucket ordered by path for pattern inspection.
--     Checks whether paths conform to the UUID/UUID/UUID.ext format.
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  name                              AS storage_path,
  metadata->>'mimetype'             AS mime_type,
  (metadata->>'size')::bigint       AS size_bytes,
  created_at,
  -- Validate path format: <agent-uuid>/<property-uuid>/<file-uuid>.<ext>
  CASE
    WHEN name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp|pdf)$'
      THEN 'VALID'
    ELSE 'INVALID_FORMAT'
  END                               AS path_format
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
ORDER BY bucket_id, name
LIMIT 50;


-- ---------------------------------------------------------------------------
-- 6f. Count of storage objects with INVALID path format (migration blocker)
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  COUNT(*) AS invalid_path_count
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
  AND name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp|pdf)$'
GROUP BY bucket_id
ORDER BY bucket_id;


-- =============================================================================
-- SECTION 7 — MEDIA DATA INTEGRITY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 7a. Does property_documents.visibility column exist?
-- ---------------------------------------------------------------------------
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable,
  'property_documents.visibility' AS expected_column
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'property_documents'
  AND column_name  = 'visibility';
-- Returns 0 rows = column missing (0005 not applied or column absent).


-- ---------------------------------------------------------------------------
-- 7b. If visibility column exists: value distribution (migration blocker check)
-- ---------------------------------------------------------------------------
-- NULL or unsupported values block migration 0005 pre-flight.
-- Run only if 7a returned a row.
-- ---------------------------------------------------------------------------
SELECT
  visibility,
  COUNT(*) AS row_count
FROM public.property_documents
GROUP BY visibility
ORDER BY visibility NULLS FIRST;


-- ---------------------------------------------------------------------------
-- 7c. property_images row count and storage path format check
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*)                         AS total_image_rows,
  COUNT(*) FILTER (
    WHERE pi.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      AND p.agent_id IS NOT NULL
      AND split_part(pi.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pi.storage_path, '/', 2) = pi.property_id::text
  )                                AS valid_path_rows,
  COUNT(*) FILTER (
    WHERE pi.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
    OR p.agent_id IS NULL
    OR split_part(pi.storage_path, '/', 1) <> p.agent_id::text
    OR split_part(pi.storage_path, '/', 2) <> pi.property_id::text
  )                                AS invalid_path_rows
FROM public.property_images pi
JOIN public.properties       p  ON p.id = pi.property_id;


-- ---------------------------------------------------------------------------
-- 7d. property_documents row count and storage path format check
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*)                         AS total_document_rows,
  COUNT(*) FILTER (
    WHERE pd.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      AND p.agent_id IS NOT NULL
      AND split_part(pd.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pd.storage_path, '/', 2) = pd.property_id::text
  )                                AS valid_path_rows,
  COUNT(*) FILTER (
    WHERE pd.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
    OR p.agent_id IS NULL
    OR split_part(pd.storage_path, '/', 1) <> p.agent_id::text
    OR split_part(pd.storage_path, '/', 2) <> pd.property_id::text
  )                                AS invalid_path_rows
FROM public.property_documents pd
JOIN public.properties          p  ON p.id = pd.property_id;


-- ---------------------------------------------------------------------------
-- 7e. property_media_cleanup_queue — existence, structure, and record count
-- ---------------------------------------------------------------------------
-- Step 1: does the table exist?
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public'
        AND table_name   = 'property_media_cleanup_queue'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS cleanup_queue_status;

-- Step 2: if it exists, its columns
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'property_media_cleanup_queue'
ORDER BY ordinal_position;

-- Step 3: record counts (safe — no data exposed beyond counts and bucket names)
SELECT
  bucket_id,
  reason,
  COUNT(*) AS record_count
FROM public.property_media_cleanup_queue
GROUP BY bucket_id, reason
ORDER BY bucket_id, reason;


-- ---------------------------------------------------------------------------
-- 7f. Orphaned cleanup queue entries
--     (entries where either property or agent FK is now NULL after cascade)
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) FILTER (WHERE property_id IS NULL) AS orphaned_property_fk,
  COUNT(*) FILTER (WHERE agent_id    IS NULL) AS orphaned_agent_fk,
  COUNT(*)                                    AS total_entries
FROM public.property_media_cleanup_queue;


-- =============================================================================
-- SECTION 8 — AGENT VERIFICATION (MIGRATION 0007)
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 8a. Does agent_verification_applications exist?
-- ---------------------------------------------------------------------------
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public'
        AND table_name   = 'agent_verification_applications'
    ) THEN 'EXISTS'
    ELSE 'MISSING — root cause of PGRST205'
  END AS agent_verification_applications_status;


-- ---------------------------------------------------------------------------
-- 8b. If it exists: columns
-- ---------------------------------------------------------------------------
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'agent_verification_applications'
ORDER BY ordinal_position;


-- ---------------------------------------------------------------------------
-- 8c. If it exists: record counts only (no personal data exposed)
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) AS total_applications
FROM public.agent_verification_applications;


-- ---------------------------------------------------------------------------
-- 8d. Does private.propvault_admin_memberships exist?
-- ---------------------------------------------------------------------------
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'private'
        AND table_name   = 'propvault_admin_memberships'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS propvault_admin_memberships_status;


-- 8e. If it exists: columns and record count (no personal data)
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'private'
  AND table_name   = 'propvault_admin_memberships'
ORDER BY ordinal_position;

SELECT COUNT(*) AS total_admin_memberships
FROM private.propvault_admin_memberships;


-- ---------------------------------------------------------------------------
-- 8f. Does private.agent_verification_decisions exist?
-- ---------------------------------------------------------------------------
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'private'
        AND table_name   = 'agent_verification_decisions'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS agent_verification_decisions_status;


-- 8g. If it exists: columns and record count (no personal data)
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'private'
  AND table_name   = 'agent_verification_decisions'
ORDER BY ordinal_position;

SELECT COUNT(*) AS total_decisions
FROM private.agent_verification_decisions;


-- ---------------------------------------------------------------------------
-- 8h. Check for all five RPCs introduced by migration 0007
-- ---------------------------------------------------------------------------
SELECT
  expected_rpc,
  CASE
    WHEN EXISTS (
      SELECT 1
      FROM pg_proc      p
      JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'public'
        AND p.proname = expected_rpc
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS status
FROM (VALUES
  ('submit_agent_verification_application'),
  ('admin_list_pending_agent_applications'),
  ('admin_get_agent_application'),
  ('admin_review_agent_application'),
  ('is_current_user_propvault_admin')
) AS expected(expected_rpc)
ORDER BY expected_rpc;


-- ---------------------------------------------------------------------------
-- 8i. Check for all private helper functions introduced by 0007
-- ---------------------------------------------------------------------------
SELECT
  expected_function,
  CASE
    WHEN EXISTS (
      SELECT 1
      FROM pg_proc      p
      JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'private'
        AND p.proname = expected_function
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS status
FROM (VALUES
  ('is_propvault_admin'),
  ('prevent_agent_verification_decision_mutation')
) AS expected(expected_function)
ORDER BY expected_function;


-- =============================================================================
-- SECTION 9 — MIGRATION STATE SUMMARY
-- =============================================================================
-- Provides a structured pass/fail checklist for each migration.
-- Run this last; it references objects discovered in sections above.
-- =============================================================================

SELECT
  migration,
  expected_object,
  object_type,
  CASE
    -- 0001: enums
    WHEN expected_object = 'listing_type'       THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_type WHERE typname = 'listing_type')       THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'property_status'    THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_type WHERE typname = 'property_status')    THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'disclosure_status'  THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_type WHERE typname = 'disclosure_status')  THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'issue_severity'     THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_type WHERE typname = 'issue_severity')     THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'verification_status' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_type WHERE typname = 'verification_status') THEN 'MATCH' ELSE 'MISSING' END)
    -- 0001: tables
    WHEN expected_object = 'public.profiles'               THEN (SELECT CASE WHEN to_regclass('public.profiles')               IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.agent_profiles'         THEN (SELECT CASE WHEN to_regclass('public.agent_profiles')         IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.agent_verifications'    THEN (SELECT CASE WHEN to_regclass('public.agent_verifications')    IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.properties'             THEN (SELECT CASE WHEN to_regclass('public.properties')             IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.property_images'        THEN (SELECT CASE WHEN to_regclass('public.property_images')        IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.property_disclosures'   THEN (SELECT CASE WHEN to_regclass('public.property_disclosures')   IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.structural_reports'     THEN (SELECT CASE WHEN to_regclass('public.structural_reports')     IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.property_issues'        THEN (SELECT CASE WHEN to_regclass('public.property_issues')        IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.builder_records'        THEN (SELECT CASE WHEN to_regclass('public.builder_records')        IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.occupancy_records'      THEN (SELECT CASE WHEN to_regclass('public.occupancy_records')      IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.property_documents'     THEN (SELECT CASE WHEN to_regclass('public.property_documents')     IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'public.rental_details'         THEN (SELECT CASE WHEN to_regclass('public.rental_details')         IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    -- 0002: columns
    WHEN expected_object = 'agent_profiles.display_name' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_profiles' AND column_name = 'display_name')
             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'agent_profiles.avatar_url' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_profiles' AND column_name = 'avatar_url')
             THEN 'MATCH' ELSE 'MISSING' END)
    -- 0003: private schema
    WHEN expected_object = 'private schema' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.schemata WHERE schema_name = 'private')
             THEN 'MATCH' ELSE 'MISSING' END)
    -- 0003: helper functions
    WHEN expected_object = 'private.is_agent_owner'          THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='is_agent_owner')          THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.is_property_agent'       THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='is_property_agent')       THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.is_verified_agent'       THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='is_verified_agent')       THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.is_public_property'      THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='is_public_property')      THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.has_verified_disclosure' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='has_verified_disclosure') THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.can_publish_property'    THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='can_publish_property')    THEN 'MATCH' ELSE 'MISSING' END)
    -- 0004: trigger function and trigger
    WHEN expected_object = 'public.handle_new_user' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='handle_new_user')
             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'trigger.on_auth_user_created' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='on_auth_user_created' AND event_object_schema='auth' AND event_object_table='users')
             THEN 'MATCH' ELSE 'MISSING' END)
    -- 0005: visibility column
    WHEN expected_object = 'property_documents.visibility' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='property_documents' AND column_name='visibility')
             THEN 'MATCH' ELSE 'MISSING' END)
    -- 0005: cleanup queue
    WHEN expected_object = 'public.property_media_cleanup_queue' THEN (
      SELECT CASE WHEN to_regclass('public.property_media_cleanup_queue') IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    -- 0005: storage buckets
    WHEN expected_object = 'bucket.property-images' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id='property-images')   THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'bucket.property-documents' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM storage.buckets WHERE id='property-documents') THEN 'MATCH' ELSE 'MISSING' END)
    -- 0005: trigger functions
    WHEN expected_object = 'private.validate_property_image_storage_path' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='validate_property_image_storage_path')  THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.validate_property_document_storage_path' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='validate_property_document_storage_path') THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.enqueue_deleted_property_media' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='enqueue_deleted_property_media') THEN 'MATCH' ELSE 'MISSING' END)
    -- 0005: storage path triggers
    WHEN expected_object = 'trigger.propvault_validate_property_image_storage_path' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='propvault_validate_property_image_storage_path' AND event_object_table='property_images')
             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'trigger.propvault_validate_property_document_storage_path' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='propvault_validate_property_document_storage_path' AND event_object_table='property_documents')
             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'trigger.propvault_enqueue_deleted_property_image' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='propvault_enqueue_deleted_property_image' AND event_object_table='property_images')
             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'trigger.propvault_enqueue_deleted_property_document' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='propvault_enqueue_deleted_property_document' AND event_object_table='property_documents')
             THEN 'MATCH' ELSE 'MISSING' END)
    -- 0006: verified-agent property write policies
    WHEN expected_object = 'policy.properties.Agents can create draft properties (verified)' THEN (
      SELECT CASE WHEN EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname='public' AND tablename='properties'
          AND policyname='Agents can create draft properties'
          AND (coalesce(qual,'')||' '||coalesce(with_check,'')) ilike '%is_verified_agent%'
      ) THEN 'MATCH' ELSE 'MISSING or UNGUARDED' END)
    WHEN expected_object = 'policy.properties.Agents can update their own properties (verified)' THEN (
      SELECT CASE WHEN EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname='public' AND tablename='properties'
          AND policyname='Agents can update their own properties'
          AND (coalesce(qual,'')||' '||coalesce(with_check,'')) ilike '%is_verified_agent%'
      ) THEN 'MATCH' ELSE 'MISSING or UNGUARDED' END)
    WHEN expected_object = 'policy.properties.Agents can delete non-published properties (verified)' THEN (
      SELECT CASE WHEN EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname='public' AND tablename='properties'
          AND policyname='Agents can delete non-published properties'
          AND (coalesce(qual,'')||' '||coalesce(with_check,'')) ilike '%is_verified_agent%'
      ) THEN 'MATCH' ELSE 'MISSING or UNGUARDED' END)
    -- 0007: tables
    WHEN expected_object = 'public.agent_verification_applications' THEN (
      SELECT CASE WHEN to_regclass('public.agent_verification_applications') IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.propvault_admin_memberships' THEN (
      SELECT CASE WHEN to_regclass('private.propvault_admin_memberships') IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.agent_verification_decisions' THEN (
      SELECT CASE WHEN to_regclass('private.agent_verification_decisions') IS NOT NULL THEN 'MATCH' ELSE 'MISSING' END)
    -- 0007: RPCs
    WHEN expected_object = 'rpc.submit_agent_verification_application'   THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='submit_agent_verification_application')   THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'rpc.admin_list_pending_agent_applications'   THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='admin_list_pending_agent_applications')   THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'rpc.admin_get_agent_application'             THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='admin_get_agent_application')             THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'rpc.admin_review_agent_application'          THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='admin_review_agent_application')          THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'rpc.is_current_user_propvault_admin'         THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='is_current_user_propvault_admin')         THEN 'MATCH' ELSE 'MISSING' END)
    -- 0007: private helpers
    WHEN expected_object = 'private.is_propvault_admin' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='is_propvault_admin') THEN 'MATCH' ELSE 'MISSING' END)
    WHEN expected_object = 'private.prevent_agent_verification_decision_mutation' THEN (SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='prevent_agent_verification_decision_mutation') THEN 'MATCH' ELSE 'MISSING' END)
    -- 0007: decision log trigger
    WHEN expected_object = 'trigger.prevent_decision_mutation' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='prevent_decision_mutation')
             THEN 'MATCH' ELSE 'MISSING' END)
    ELSE 'NOT VERIFIABLE'
  END AS status
FROM (VALUES
  -- 0001
  ('0001', 'listing_type',                             'ENUM'),
  ('0001', 'property_status',                          'ENUM'),
  ('0001', 'disclosure_status',                        'ENUM'),
  ('0001', 'issue_severity',                           'ENUM'),
  ('0001', 'verification_status',                      'ENUM'),
  ('0001', 'public.profiles',                          'TABLE'),
  ('0001', 'public.agent_profiles',                    'TABLE'),
  ('0001', 'public.agent_verifications',               'TABLE'),
  ('0001', 'public.properties',                        'TABLE'),
  ('0001', 'public.property_images',                   'TABLE'),
  ('0001', 'public.property_disclosures',              'TABLE'),
  ('0001', 'public.structural_reports',                'TABLE'),
  ('0001', 'public.property_issues',                   'TABLE'),
  ('0001', 'public.builder_records',                   'TABLE'),
  ('0001', 'public.occupancy_records',                 'TABLE'),
  ('0001', 'public.property_documents',                'TABLE'),
  ('0001', 'public.rental_details',                    'TABLE'),
  -- 0002
  ('0002', 'agent_profiles.display_name',              'COLUMN'),
  ('0002', 'agent_profiles.avatar_url',                'COLUMN'),
  -- 0003
  ('0003', 'private schema',                           'SCHEMA'),
  ('0003', 'private.is_agent_owner',                   'FUNCTION'),
  ('0003', 'private.is_property_agent',                'FUNCTION'),
  ('0003', 'private.is_verified_agent',                'FUNCTION'),
  ('0003', 'private.is_public_property',               'FUNCTION'),
  ('0003', 'private.has_verified_disclosure',          'FUNCTION'),
  ('0003', 'private.can_publish_property',             'FUNCTION'),
  -- 0004
  ('0004', 'public.handle_new_user',                   'FUNCTION'),
  ('0004', 'trigger.on_auth_user_created',             'TRIGGER'),
  -- 0005
  ('0005', 'property_documents.visibility',            'COLUMN'),
  ('0005', 'public.property_media_cleanup_queue',      'TABLE'),
  ('0005', 'bucket.property-images',                   'STORAGE BUCKET'),
  ('0005', 'bucket.property-documents',                'STORAGE BUCKET'),
  ('0005', 'private.validate_property_image_storage_path',   'FUNCTION'),
  ('0005', 'private.validate_property_document_storage_path','FUNCTION'),
  ('0005', 'private.enqueue_deleted_property_media',         'FUNCTION'),
  ('0005', 'trigger.propvault_validate_property_image_storage_path',    'TRIGGER'),
  ('0005', 'trigger.propvault_validate_property_document_storage_path', 'TRIGGER'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_image',          'TRIGGER'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_document',       'TRIGGER'),
  -- 0006
  ('0006', 'policy.properties.Agents can create draft properties (verified)',          'RLS POLICY'),
  ('0006', 'policy.properties.Agents can update their own properties (verified)',      'RLS POLICY'),
  ('0006', 'policy.properties.Agents can delete non-published properties (verified)', 'RLS POLICY'),
  -- 0007
  ('0007', 'public.agent_verification_applications',   'TABLE'),
  ('0007', 'private.propvault_admin_memberships',      'TABLE'),
  ('0007', 'private.agent_verification_decisions',     'TABLE'),
  ('0007', 'rpc.submit_agent_verification_application','FUNCTION'),
  ('0007', 'rpc.admin_list_pending_agent_applications','FUNCTION'),
  ('0007', 'rpc.admin_get_agent_application',          'FUNCTION'),
  ('0007', 'rpc.admin_review_agent_application',       'FUNCTION'),
  ('0007', 'rpc.is_current_user_propvault_admin',      'FUNCTION'),
  ('0007', 'private.is_propvault_admin',               'FUNCTION'),
  ('0007', 'private.prevent_agent_verification_decision_mutation', 'FUNCTION'),
  ('0007', 'trigger.prevent_decision_mutation',        'TRIGGER')
) AS expected(migration, expected_object, object_type)
ORDER BY migration, object_type, expected_object;


-- =============================================================================
-- SECTION 10 — UNEXPECTED OBJECTS DETECTION
-- =============================================================================
-- Detects objects that exist in production but are NOT in the expected set.
-- These may be manual changes, legacy artifacts, or partially-applied migrations.
-- =============================================================================

-- 10a. Unexpected tables in public and private schemas
SELECT
  table_schema,
  table_name,
  'UNEXPECTED — not in expected post-migration schema' AS classification
FROM information_schema.tables
WHERE table_schema IN ('public', 'private')
  AND table_type = 'BASE TABLE'
  AND table_name NOT IN (
    'profiles', 'agent_profiles', 'agent_verifications',
    'properties', 'property_images', 'property_disclosures',
    'structural_reports', 'property_issues', 'builder_records',
    'occupancy_records', 'property_documents', 'rental_details',
    'property_media_cleanup_queue',          -- 0005
    'agent_verification_applications',       -- 0007
    'propvault_admin_memberships',           -- 0007
    'agent_verification_decisions'           -- 0007
  )
ORDER BY table_schema, table_name;


-- 10b. Unexpected functions in private schema
SELECT
  n.nspname   AS schema_name,
  p.proname   AS function_name,
  'UNEXPECTED — not in expected post-migration function set' AS classification
FROM pg_proc       p
JOIN pg_namespace  n ON n.oid = p.pronamespace
WHERE n.nspname = 'private'
  AND p.proname NOT IN (
    'is_agent_owner',
    'is_property_agent',
    'is_verified_agent',
    'is_public_property',
    'has_verified_disclosure',
    'can_publish_property',
    'validate_property_image_storage_path',
    'validate_property_document_storage_path',
    'enqueue_deleted_property_media',
    'is_propvault_admin',
    'prevent_agent_verification_decision_mutation'
  )
ORDER BY p.proname;


-- 10c. Unexpected storage.objects policies (any non-Propvault policy is a risk)
SELECT
  policyname,
  cmd,
  roles,
  'UNEXPECTED — does not start with ''Propvault'' prefix' AS classification
FROM pg_policies
WHERE schemaname = 'storage'
  AND tablename  = 'objects'
  AND policyname NOT LIKE 'Propvault %'
ORDER BY policyname;


-- 10d. Known-name storage policies that should have been dropped by 0005
--      (the upload/remove policies for authenticated are intentionally dropped at end of 0005)
SELECT
  policyname,
  cmd,
  roles,
  'UNEXPECTED — this write policy should have been dropped by migration 0005' AS classification
FROM pg_policies
WHERE schemaname = 'storage'
  AND tablename  = 'objects'
  AND policyname IN (
    'Propvault agents can upload property images',
    'Propvault agents can remove property images',
    'Propvault agents can upload property documents',
    'Propvault agents can remove property documents'
  )
ORDER BY policyname;


-- =============================================================================
-- SECTION 11 — PROPERTY-LEVEL DATA COUNTS
-- =============================================================================
-- Safe aggregate counts to understand data volume and identify
-- property-document/image orphans without exposing personal data.
-- =============================================================================

SELECT
  'properties'              AS table_name,
  COUNT(*)                  AS total_rows,
  COUNT(*) FILTER (WHERE status = 'DRAFT')     AS draft_count,
  COUNT(*) FILTER (WHERE status = 'PUBLISHED') AS published_count,
  COUNT(*) FILTER (WHERE status = 'ARCHIVED')  AS archived_count,
  COUNT(*) FILTER (WHERE agent_id IS NULL)     AS no_agent_count
FROM public.properties;

SELECT
  'agent_profiles'          AS table_name,
  COUNT(*)                  AS total_rows
FROM public.agent_profiles;

SELECT
  'agent_verifications'     AS table_name,
  COUNT(*)                  AS total_rows,
  COUNT(*) FILTER (WHERE status = 'PENDING')  AS pending_count,
  COUNT(*) FILTER (WHERE status = 'VERIFIED') AS verified_count,
  COUNT(*) FILTER (WHERE status = 'REJECTED') AS rejected_count
FROM public.agent_verifications;

SELECT
  'property_images'         AS table_name,
  COUNT(*)                  AS total_rows
FROM public.property_images;

SELECT
  'property_documents'      AS table_name,
  COUNT(*)                  AS total_rows
FROM public.property_documents;

-- =============================================================================
-- END OF AUDIT SCRIPT
-- =============================================================================
--
-- SAFETY CONFIRMATION:
--   This script contains ZERO write operations.
--   Every statement is a SELECT, information_schema query, pg_catalog query,
--   or storage.buckets/storage.objects SELECT.
--   No CREATE, ALTER, DROP, TRUNCATE, INSERT, UPDATE, or DELETE appears anywhere.
--   No environment variables, passwords, API keys, or service-role keys are
--   read, printed, or referenced.
--   This script is safe to run against the production Supabase database
--   (project "Propvault") without any risk to data or schema integrity.
--
-- NEXT STEP:
--   Run in the Supabase SQL Editor (production project only).
--   Copy the full output and share it to proceed with Stage 2 analysis.
-- =============================================================================

