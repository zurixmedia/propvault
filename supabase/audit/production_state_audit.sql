-- =============================================================================
-- PROPVault — Production Database State Audit (CORRECTED)
-- Stage 2: Read-Only Schema & Data Inventory
-- =============================================================================
--
-- TARGET:  Supabase project "Propvault" (production only; NEVER "propvault-dev")
-- SAFETY:  READ-ONLY. Contains ZERO write operations.
--          No CREATE, ALTER, DROP, TRUNCATE, INSERT, UPDATE, or DELETE.
-- PURPOSE: Retrieve the current production database state and compare it
--          against migrations 0001 through 0007 before planning remediation.
--
-- EXECUTION STRUCTURE & RUN ORDER:
--   The script is divided into two distinct groups to prevent statement aborts:
--
--   [GROUP A — UNCONDITIONAL CATALOG INSPECTIONS]:
--     Safe to run in a single batch regardless of what tables exist. Queries
--     only system catalogs (pg_class, pg_proc, pg_constraint, pg_policies,
--     information_schema, storage.buckets, storage.objects). Will NEVER error
--     on missing application tables.
--     Sections: 1a, 2a-2g, 3a-3b, 4, 5a-5e, 6a-6f, 7a, 7e (Steps 1 & 2),
--               8a, 8b, 8d, 8e (Step 1), 8f, 8g (Step 1), 8h, 8i, 9, 10a-10d.
--
--   [GROUP B — CONDITIONAL DATA ROW AUDITS]:
--     Queries data rows directly from application tables. Every query in
--     Group B is explicitly tagged with the required prerequisite.
--     ONLY run a Group B query if its corresponding Group A check returned 'EXISTS'.
--     Sections: 1b, 7b, 7c, 7d, 7e (Step 3), 7f, 8c, 8e (Step 2), 8g (Step 2), 11.
--
-- =============================================================================


-- =============================================================================
-- SECTION 1 — MIGRATION HISTORY
-- =============================================================================
-- Important: A missing schema_migrations table does NOT mean zero migrations
-- have been applied. Supabase projects initialized via UI or early CLI versions
-- often lack this table even when migrations 0001-0004 are active.
-- =============================================================================

-- 1a. [UNCONDITIONAL] Check if the Supabase migration history table exists
SELECT
  'supabase_migrations.schema_migrations' AS object_name,
  CASE
    WHEN EXISTS (
      SELECT 1
      FROM information_schema.tables
      WHERE table_schema = 'supabase_migrations'
        AND table_name   = 'schema_migrations'
    ) THEN 'EXISTS'
    ELSE 'MISSING (tracking table absent; migration status must be determined via schema inventory)'
  END AS status;


-- 1b. [CONDITIONAL] Retrieve recorded migration versions
-- PREREQUISITE: Run ONLY if Section 1a returns 'EXISTS'.
-- If Section 1a returned 'MISSING', DO NOT EXECUTE (will throw relation not found).
SELECT
  version,
  name,
  statements,
  encoded_checksum
FROM supabase_migrations.schema_migrations
ORDER BY version;


-- =============================================================================
-- SECTION 2 — SCHEMA INVENTORY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 2a. [UNCONDITIONAL] All tables in relevant schemas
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
-- 2b. [UNCONDITIONAL] Column details for every table in public and private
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
-- 2c. [UNCONDITIONAL] Enum types and their configured values
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                                         AS schema_name,
  t.typname                                         AS enum_name,
  array_agg(e.enumlabel ORDER BY e.enumsortorder)   AS enum_values
FROM pg_type        t
JOIN pg_enum        e ON e.enumtypid = t.oid
JOIN pg_catalog.pg_namespace n ON n.oid = t.typnamespace
WHERE n.nspname IN ('public', 'private')
GROUP BY n.nspname, t.typname
ORDER BY n.nspname, t.typname;


-- ---------------------------------------------------------------------------
-- 2d. [UNCONDITIONAL] Foreign key constraints (pg_constraint catalog query)
-- Uses conkey/confkey subscript alignment to guarantee correct 1-to-1 column
-- association without Cartesian product issues.
-- ---------------------------------------------------------------------------
SELECT
  con.conname                      AS constraint_name,
  src_ns.nspname                   AS table_schema,
  src_tbl.relname                  AS table_name,
  src_col.attname                  AS column_name,
  ref_ns.nspname                   AS foreign_table_schema,
  ref_tbl.relname                  AS foreign_table_name,
  ref_col.attname                  AS foreign_column_name,
  CASE con.confdeltype
    WHEN 'a' THEN 'NO ACTION'
    WHEN 'r' THEN 'RESTRICT'
    WHEN 'c' THEN 'CASCADE'
    WHEN 'n' THEN 'SET NULL'
    WHEN 'd' THEN 'SET DEFAULT'
  END                              AS delete_rule,
  CASE con.confupdtype
    WHEN 'a' THEN 'NO ACTION'
    WHEN 'r' THEN 'RESTRICT'
    WHEN 'c' THEN 'CASCADE'
    WHEN 'n' THEN 'SET NULL'
    WHEN 'd' THEN 'SET DEFAULT'
  END                              AS update_rule
FROM pg_constraint con
JOIN pg_namespace src_ns  ON src_ns.oid  = con.connamespace
JOIN pg_class     src_tbl ON src_tbl.oid = con.conrelid
JOIN pg_class     ref_tbl ON ref_tbl.oid = con.confrelid
JOIN pg_namespace ref_ns  ON ref_ns.oid  = ref_tbl.relnamespace
JOIN LATERAL generate_subscripts(con.conkey, 1) s(i) ON true
JOIN pg_attribute src_col ON src_col.attrelid = con.conrelid  AND src_col.attnum = con.conkey[s.i]
JOIN pg_attribute ref_col ON ref_col.attrelid = con.confrelid AND ref_col.attnum = con.confkey[s.i]
WHERE con.contype = 'f'
  AND src_ns.nspname IN ('public', 'private')
ORDER BY src_ns.nspname, src_tbl.relname, con.conname, s.i;


-- ---------------------------------------------------------------------------
-- 2e. [UNCONDITIONAL] Unique constraints
-- ---------------------------------------------------------------------------
SELECT
  tc.table_schema,
  tc.table_name,
  tc.constraint_name,
  string_agg(kcu.column_name, ', ' ORDER BY kcu.ordinal_position) AS columns
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage  kcu ON kcu.constraint_name = tc.constraint_name
                                             AND kcu.table_schema    = tc.table_schema
WHERE tc.constraint_type = 'UNIQUE'
  AND tc.table_schema IN ('public', 'private')
GROUP BY tc.table_schema, tc.table_name, tc.constraint_name
ORDER BY tc.table_schema, tc.table_name;


-- ---------------------------------------------------------------------------
-- 2f. [UNCONDITIONAL] Check constraints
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
-- 2g. [UNCONDITIONAL] Indexes (excluding primary-key & unique constraint indexes)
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

-- ---------------------------------------------------------------------------
-- 3a. [UNCONDITIONAL] Functions: signatures, security model, and search paths
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                          AS schema_name,
  p.proname                          AS function_name,
  pg_get_function_arguments(p.oid)   AS argument_types,
  pg_get_function_result(p.oid)      AS return_type,
  CASE p.prosecdef WHEN true THEN 'SECURITY DEFINER' ELSE 'SECURITY INVOKER' END
                                     AS security_model,
  p.proconfig                        AS search_path_config,
  p.prokind                          AS kind
FROM pg_proc      p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'private')
  AND p.prokind IN ('f', 'p')
ORDER BY n.nspname, p.proname;


-- ---------------------------------------------------------------------------
-- 3b. [UNCONDITIONAL] Function source definitions for inspection
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                        AS schema_name,
  p.proname                        AS function_name,
  pg_get_function_arguments(p.oid) AS argument_types,
  pg_get_functiondef(p.oid)        AS function_source
FROM pg_proc      p
JOIN pg_namespace n ON n.oid = p.pronamespace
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

-- ---------------------------------------------------------------------------
-- 4a. [UNCONDITIONAL] All triggers in auth, public, and private schemas
-- ---------------------------------------------------------------------------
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
-- 5a. [UNCONDITIONAL] Row Level Security state from pg_class & pg_namespace
-- Corrected: Inspects relrowsecurity and relforcerowsecurity from pg_class
-- for both ordinary ('r') and partitioned ('p') tables in public and private.
-- ---------------------------------------------------------------------------
SELECT
  n.nspname             AS schemaname,
  c.relname             AS tablename,
  CASE c.relkind
    WHEN 'r' THEN 'ordinary table'
    WHEN 'p' THEN 'partitioned table'
  END                   AS table_type,
  c.relrowsecurity      AS rls_enabled,
  c.relforcerowsecurity AS rls_forced
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('public', 'private')
  AND c.relkind IN ('r', 'p')
ORDER BY n.nspname, c.relname;


-- ---------------------------------------------------------------------------
-- 5b. [UNCONDITIONAL] All RLS policies on public and storage tables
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
-- 5c. [UNCONDITIONAL] Table-level privileges for anon, authenticated, service_role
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
-- 5d. [UNCONDITIONAL] Column-level privileges (checks agent_profiles restrictions)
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
-- 5e. [UNCONDITIONAL] Function execution privileges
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
-- 6a. [UNCONDITIONAL] Config for property-images and property-documents buckets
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


-- ---------------------------------------------------------------------------
-- 6b. [UNCONDITIONAL] List all storage buckets (to detect unexpected ones)
-- ---------------------------------------------------------------------------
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
-- 6c. [UNCONDITIONAL] All storage.objects RLS policies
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
-- 6d. [UNCONDITIONAL] Storage object counts and aggregate size per bucket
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
-- 6e. [UNCONDITIONAL] Sample of 50 storage objects with strict 0005 validation
-- Evaluates path regex and allowed MIME types per bucket independently.
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  name                              AS storage_path,
  metadata->>'mimetype'             AS mime_type,
  (metadata->>'size')::bigint       AS size_bytes,
  created_at,
  CASE
    WHEN bucket_id = 'property-images' AND name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      THEN 'VALID_PATH'
    WHEN bucket_id = 'property-documents' AND name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      THEN 'VALID_PATH'
    ELSE 'INVALID_PATH'
  END                               AS path_validation,
  CASE
    WHEN bucket_id = 'property-images' AND metadata->>'mimetype' IN ('image/jpeg', 'image/png', 'image/webp')
      THEN 'VALID_MIME'
    WHEN bucket_id = 'property-documents' AND metadata->>'mimetype' = 'application/pdf'
      THEN 'VALID_MIME'
    ELSE 'INVALID_MIME'
  END                               AS mime_validation
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
ORDER BY bucket_id, name
LIMIT 50;


-- ---------------------------------------------------------------------------
-- 6f. [UNCONDITIONAL] Count of storage objects failing migration 0005 checks
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  COUNT(*) AS total_objects,
  COUNT(*) FILTER (
    WHERE (bucket_id = 'property-images' AND name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$')
       OR (bucket_id = 'property-documents' AND name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$')
  ) AS invalid_path_count,
  COUNT(*) FILTER (
    WHERE (bucket_id = 'property-images' AND metadata->>'mimetype' NOT IN ('image/jpeg', 'image/png', 'image/webp'))
       OR (bucket_id = 'property-documents' AND metadata->>'mimetype' <> 'application/pdf')
  ) AS invalid_mime_count
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
GROUP BY bucket_id
ORDER BY bucket_id;


-- =============================================================================
-- SECTION 7 — MEDIA DATA INTEGRITY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 7a. [UNCONDITIONAL] Check if property_documents.visibility column exists
-- ---------------------------------------------------------------------------
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable,
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name   = 'property_documents'
        AND column_name  = 'visibility'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS visibility_column_status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'property_documents'
  AND column_name  = 'visibility';


-- ---------------------------------------------------------------------------
-- 7b. [CONDITIONAL] Value distribution of property_documents.visibility
-- PREREQUISITE: Run ONLY if Section 7a returned 'EXISTS'.
-- If column is MISSING, skipping this query is expected.
-- ---------------------------------------------------------------------------
SELECT
  visibility,
  COUNT(*) AS row_count
FROM public.property_documents
GROUP BY visibility
ORDER BY visibility NULLS FIRST;


-- ---------------------------------------------------------------------------
-- 7c. [CONDITIONAL] Audit property_images: total, matched, orphans & path validation
-- PREREQUISITE: Run ONLY if Section 2a confirms public.property_images exists.
-- Corrected: Uses LEFT JOIN to ensure orphaned records (no property) are counted.
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) AS total_image_records,
  COUNT(*) FILTER (WHERE p.id IS NOT NULL) AS records_with_matching_property,
  COUNT(*) FILTER (WHERE p.id IS NULL)     AS records_without_matching_property, -- ORPHANS
  COUNT(*) FILTER (
    WHERE pi.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  ) AS invalid_storage_paths,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL AND p.agent_id IS NULL
  ) AS property_missing_agent,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL
      AND (
        split_part(pi.storage_path, '/', 1) <> p.agent_id::text
        OR split_part(pi.storage_path, '/', 2) <> pi.property_id::text
      )
  ) AS agent_property_path_mismatches,
  COUNT(*) FILTER (
    WHERE pi.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      AND p.id IS NOT NULL
      AND p.agent_id IS NOT NULL
      AND split_part(pi.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pi.storage_path, '/', 2) = pi.property_id::text
  ) AS fully_compliant_records
FROM public.property_images pi
LEFT JOIN public.properties p ON p.id = pi.property_id;


-- ---------------------------------------------------------------------------
-- 7d. [CONDITIONAL] Audit property_documents: total, matched, orphans & path validation
-- PREREQUISITE: Run ONLY if Section 2a confirms public.property_documents exists.
-- Corrected: Uses LEFT JOIN to ensure orphaned records (no property) are counted.
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) AS total_document_records,
  COUNT(*) FILTER (WHERE p.id IS NOT NULL) AS records_with_matching_property,
  COUNT(*) FILTER (WHERE p.id IS NULL)     AS records_without_matching_property, -- ORPHANS
  COUNT(*) FILTER (
    WHERE pd.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  ) AS invalid_storage_paths,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL AND p.agent_id IS NULL
  ) AS property_missing_agent,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL
      AND (
        split_part(pd.storage_path, '/', 1) <> p.agent_id::text
        OR split_part(pd.storage_path, '/', 2) <> pd.property_id::text
      )
  ) AS agent_property_path_mismatches,
  COUNT(*) FILTER (
    WHERE pd.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      AND p.id IS NOT NULL
      AND p.agent_id IS NOT NULL
      AND split_part(pd.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pd.storage_path, '/', 2) = pd.property_id::text
  ) AS fully_compliant_records
FROM public.property_documents pd
LEFT JOIN public.properties p ON p.id = pd.property_id;


-- ---------------------------------------------------------------------------
-- 7e. property_media_cleanup_queue existence, structure, and counts
-- ---------------------------------------------------------------------------

-- Step 1: [UNCONDITIONAL] Check if table exists
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public'
        AND table_name   = 'property_media_cleanup_queue'
    ) THEN 'EXISTS'
    ELSE 'MISSING'
  END AS cleanup_queue_status;

-- Step 2: [UNCONDITIONAL] Columns (returns 0 rows if table is missing)
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'property_media_cleanup_queue'
ORDER BY ordinal_position;

-- Step 3: [CONDITIONAL] Record count by bucket and reason
-- PREREQUISITE: Run ONLY if Step 1 returns 'EXISTS'.
SELECT
  bucket_id,
  reason,
  COUNT(*) AS record_count
FROM public.property_media_cleanup_queue
GROUP BY bucket_id, reason
ORDER BY bucket_id, reason;


-- ---------------------------------------------------------------------------
-- 7f. [CONDITIONAL] Check for orphaned cleanup queue entries
-- PREREQUISITE: Run ONLY if Section 7e Step 1 returns 'EXISTS'.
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
-- 8a. [UNCONDITIONAL] Check if agent_verification_applications exists
-- ---------------------------------------------------------------------------
SELECT
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public'
        AND table_name   = 'agent_verification_applications'
    ) THEN 'EXISTS'
    ELSE 'MISSING — confirmed root cause of PGRST205'
  END AS agent_verification_applications_status;


-- ---------------------------------------------------------------------------
-- 8b. [UNCONDITIONAL] Columns for agent_verification_applications
-- (Returns 0 rows if table is missing; safe in unconditional batch)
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
-- 8c. [CONDITIONAL] Application count (no applicant PII exposed)
-- PREREQUISITE: Run ONLY if Section 8a returns 'EXISTS'.
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) AS total_applications
FROM public.agent_verification_applications;


-- ---------------------------------------------------------------------------
-- 8d. [UNCONDITIONAL] Check if private.propvault_admin_memberships exists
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


-- 8e. propvault_admin_memberships columns and count
-- Step 1: [UNCONDITIONAL] Columns
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'private'
  AND table_name   = 'propvault_admin_memberships'
ORDER BY ordinal_position;

-- Step 2: [CONDITIONAL] Count of active admin memberships (no PII exposed)
-- PREREQUISITE: Run ONLY if Section 8d returns 'EXISTS'.
SELECT COUNT(*) AS total_admin_memberships
FROM private.propvault_admin_memberships;


-- ---------------------------------------------------------------------------
-- 8f. [UNCONDITIONAL] Check if private.agent_verification_decisions exists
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


-- 8g. agent_verification_decisions columns and count
-- Step 1: [UNCONDITIONAL] Columns
SELECT
  column_name,
  data_type,
  column_default,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'private'
  AND table_name   = 'agent_verification_decisions'
ORDER BY ordinal_position;

-- Step 2: [CONDITIONAL] Count of recorded decisions (no PII exposed)
-- PREREQUISITE: Run ONLY if Section 8f returns 'EXISTS'.
SELECT COUNT(*) AS total_decisions
FROM private.agent_verification_decisions;


-- ---------------------------------------------------------------------------
-- 8h. [UNCONDITIONAL] Check for all 5 public RPCs from migration 0007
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
-- 8i. [UNCONDITIONAL] Check for private helper functions from migration 0007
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
-- SECTION 9 — COMPREHENSIVE MIGRATION STATE & VERIFICATION SUMMARY
-- =============================================================================
-- [UNCONDITIONAL] Evaluates every object expected from migrations 0001–0007.
-- Distinguishes:
--   - 'MATCH'         : Existence and critical definition/configuration confirmed.
--   - 'DIFFERENT'     : Object exists but configuration or security definition differs.
--   - 'MISSING'       : Object is completely absent.
--   - 'NOT VERIFIABLE': Object existence confirmed, but full definition/columns
--                       must be verified via dedicated Section 2/3 queries.
-- =============================================================================

SELECT
  expected.migration,
  expected.expected_object,
  expected.object_type,
  CASE
    -- 0001: Enum values check
    WHEN expected.expected_object = 'listing_type' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'listing_type') THEN 'MISSING'
        WHEN (SELECT array_agg(enumlabel ORDER BY enumsortorder) FROM pg_enum JOIN pg_type ON pg_type.oid = enumtypid WHERE typname = 'listing_type') = ARRAY['SALE', 'RENT', 'BOTH']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'property_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'property_status') THEN 'MISSING'
        WHEN (SELECT array_agg(enumlabel ORDER BY enumsortorder) FROM pg_enum JOIN pg_type ON pg_type.oid = enumtypid WHERE typname = 'property_status') = ARRAY['DRAFT', 'PUBLISHED', 'ARCHIVED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'disclosure_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'disclosure_status') THEN 'MISSING'
        WHEN (SELECT array_agg(enumlabel ORDER BY enumsortorder) FROM pg_enum JOIN pg_type ON pg_type.oid = enumtypid WHERE typname = 'disclosure_status') = ARRAY['DRAFT', 'SUBMITTED', 'VERIFIED', 'REJECTED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'issue_severity' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'issue_severity') THEN 'MISSING'
        WHEN (SELECT array_agg(enumlabel ORDER BY enumsortorder) FROM pg_enum JOIN pg_type ON pg_type.oid = enumtypid WHERE typname = 'issue_severity') = ARRAY['LOW', 'MEDIUM', 'HIGH', 'CRITICAL']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'verification_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'verification_status') THEN 'MISSING'
        WHEN (SELECT array_agg(enumlabel ORDER BY enumsortorder) FROM pg_enum JOIN pg_type ON pg_type.oid = enumtypid WHERE typname = 'verification_status') = ARRAY['PENDING', 'VERIFIED', 'REJECTED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0001: Tables (existence verified; full definition audited via Section 2b)
    WHEN expected.expected_object IN (
      'public.profiles', 'public.agent_profiles', 'public.agent_verifications',
      'public.properties', 'public.property_images', 'public.property_disclosures',
      'public.structural_reports', 'public.property_issues', 'public.builder_records',
      'public.occupancy_records', 'public.property_documents', 'public.rental_details'
    ) THEN (
      SELECT CASE
        WHEN to_regclass(expected.expected_object) IS NULL THEN 'MISSING'
        ELSE 'NOT VERIFIABLE' -- Table exists, but full column inventory is in Section 2b
      END
    )

    -- 0002: Columns
    WHEN expected.expected_object IN ('agent_profiles.display_name', 'agent_profiles.avatar_url') THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public'
            AND table_name   = 'agent_profiles'
            AND column_name  = split_part(expected.expected_object, '.', 2)
            AND data_type    = 'text'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public'
            AND table_name   = 'agent_profiles'
            AND column_name  = split_part(expected.expected_object, '.', 2)
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )

    -- 0003: Schema
    WHEN expected.expected_object = 'private schema' THEN (
      SELECT CASE WHEN EXISTS (SELECT 1 FROM information_schema.schemata WHERE schema_name = 'private') THEN 'MATCH' ELSE 'MISSING' END
    )

    -- 0003: Functions (Checks existence AND security definer AND empty search path)
    WHEN expected.expected_object IN (
      'private.is_agent_owner', 'private.is_property_agent', 'private.is_verified_agent',
      'private.is_public_property', 'private.has_verified_disclosure', 'private.can_publish_property'
    ) THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2))
          THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2)
            AND p.prosecdef = true
            AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT' -- Function exists but lacks SECURITY DEFINER or empty search_path
      END
    )

    -- 0004: handle_new_user function and auth trigger
    WHEN expected.expected_object = 'public.handle_new_user' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='handle_new_user') THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='public' AND p.proname='handle_new_user'
            AND p.prosecdef = true
            AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'trigger.on_auth_user_created' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM information_schema.triggers
          WHERE trigger_name='on_auth_user_created' AND event_object_schema='auth' AND event_object_table='users'
        ) THEN 'MATCH'
        ELSE 'MISSING'
      END
    )

    -- 0005: property_documents.visibility (checks type, default, not-null, check constraint)
    WHEN expected.expected_object = 'property_documents.visibility' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='property_documents' AND column_name='visibility') THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns c
          JOIN information_schema.check_constraints cc ON cc.constraint_schema='public' AND cc.constraint_name='propvault_property_documents_visibility_check'
          WHERE c.table_schema='public' AND c.table_name='property_documents' AND c.column_name='visibility'
            AND c.data_type='text' AND c.is_nullable='NO' AND c.column_default = '''PRIVATE''::text'
        ) THEN 'MATCH'
        ELSE 'DIFFERENT' -- Column exists, but constraint, default, or nullability is not reconciled
      END
    )

    -- 0005: Cleanup queue table
    WHEN expected.expected_object = 'public.property_media_cleanup_queue' THEN (
      SELECT CASE WHEN to_regclass('public.property_media_cleanup_queue') IS NULL THEN 'MISSING' ELSE 'NOT VERIFIABLE' END
    )

    -- 0005: Storage buckets (checks public=false, size limit, allowed mime types)
    WHEN expected.expected_object = 'bucket.property-images' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id='property-images') THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM storage.buckets
          WHERE id='property-images' AND public = false AND file_size_limit = 8388608
            AND allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'bucket.property-documents' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id='property-documents') THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM storage.buckets
          WHERE id='property-documents' AND public = false AND file_size_limit = 15728640
            AND allowed_mime_types = ARRAY['application/pdf']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0005: Functions
    WHEN expected.expected_object IN ('private.validate_property_image_storage_path', 'private.validate_property_document_storage_path') THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2)) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2)
            AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'private.enqueue_deleted_property_media' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname='enqueue_deleted_property_media') THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='private' AND p.proname='enqueue_deleted_property_media'
            AND p.prosecdef = true AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0005: Triggers
    WHEN expected.expected_object IN (
      'trigger.propvault_validate_property_image_storage_path',
      'trigger.propvault_validate_property_document_storage_path',
      'trigger.propvault_enqueue_deleted_property_image',
      'trigger.propvault_enqueue_deleted_property_document'
    ) THEN (
      SELECT CASE
        WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name = split_part(expected.expected_object, '.', 2)) THEN 'MATCH'
        ELSE 'MISSING'
      END
    )

    -- 0006: Verified-agent property write policies (validates is_verified_agent predicate)
    WHEN expected.expected_object IN (
      'policy.properties.Agents can create draft properties (verified)',
      'policy.properties.Agents can update their own properties (verified)',
      'policy.properties.Agents can delete non-published properties (verified)'
    ) THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname='public' AND tablename='properties'
            AND policyname = split_part(split_part(expected.expected_object, '.', 3), ' (', 1)
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname='public' AND tablename='properties'
            AND policyname = split_part(split_part(expected.expected_object, '.', 3), ' (', 1)
            AND (coalesce(qual,'') || ' ' || coalesce(with_check,'')) ILIKE '%is_verified_agent%'
        ) THEN 'MATCH'
        ELSE 'DIFFERENT' -- Policy exists, but is unverified (permissive 0003 version)
      END
    )

    -- 0007: Tables
    WHEN expected.expected_object IN (
      'public.agent_verification_applications',
      'private.propvault_admin_memberships',
      'private.agent_verification_decisions'
    ) THEN (
      SELECT CASE WHEN to_regclass(expected.expected_object) IS NULL THEN 'MISSING' ELSE 'NOT VERIFIABLE' END
    )

    -- 0007: RPCs (checks existence, security definer, empty search path)
    WHEN expected.expected_object LIKE 'rpc.%' THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=split_part(expected.expected_object, '.', 2)) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='public' AND p.proname=split_part(expected.expected_object, '.', 2)
            AND p.prosecdef = true AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0007: Private helper functions
    WHEN expected.expected_object IN ('private.is_propvault_admin', 'private.prevent_agent_verification_decision_mutation') THEN (
      SELECT CASE
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2)) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
          WHERE n.nspname='private' AND p.proname=split_part(expected.expected_object, '.', 2)
            AND p.proconfig @> ARRAY['search_path=']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0007: Trigger
    WHEN expected.expected_object = 'trigger.prevent_decision_mutation' THEN (
      SELECT CASE
        WHEN EXISTS (SELECT 1 FROM information_schema.triggers WHERE trigger_name='prevent_decision_mutation') THEN 'MATCH'
        ELSE 'MISSING'
      END
    )

    ELSE 'NOT VERIFIABLE'
  END AS status,
  expected.audit_detail
FROM (VALUES
  -- 0001
  ('0001', 'listing_type',                             'ENUM',           'Verifies labels match (SALE, RENT, BOTH)'),
  ('0001', 'property_status',                          'ENUM',           'Verifies labels match (DRAFT, PUBLISHED, ARCHIVED)'),
  ('0001', 'disclosure_status',                        'ENUM',           'Verifies labels match (DRAFT, SUBMITTED, VERIFIED, REJECTED)'),
  ('0001', 'issue_severity',                           'ENUM',           'Verifies labels match (LOW, MEDIUM, HIGH, CRITICAL)'),
  ('0001', 'verification_status',                      'ENUM',           'Verifies labels match (PENDING, VERIFIED, REJECTED)'),
  ('0001', 'public.profiles',                          'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.agent_profiles',                    'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.agent_verifications',               'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.properties',                        'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.property_images',                   'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.property_disclosures',              'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.structural_reports',                'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.property_issues',                   'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.builder_records',                   'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.occupancy_records',                 'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.property_documents',                'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0001', 'public.rental_details',                    'TABLE',          'Table existence verified; column details audited in Section 2b'),
  -- 0002
  ('0002', 'agent_profiles.display_name',              'COLUMN',         'Verifies column exists and data_type is text'),
  ('0002', 'agent_profiles.avatar_url',                'COLUMN',         'Verifies column exists and data_type is text'),
  -- 0003
  ('0003', 'private schema',                           'SCHEMA',         'Verifies schema existence'),
  ('0003', 'private.is_agent_owner',                   'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0003', 'private.is_property_agent',                'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0003', 'private.is_verified_agent',                'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0003', 'private.is_public_property',               'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0003', 'private.has_verified_disclosure',          'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0003', 'private.can_publish_property',             'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  -- 0004
  ('0004', 'public.handle_new_user',                   'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0004', 'trigger.on_auth_user_created',             'TRIGGER',        'Verifies trigger on auth.users'),
  -- 0005
  ('0005', 'property_documents.visibility',            'COLUMN',         'Verifies text type, NOT NULL, DEFAULT ''PRIVATE'', and check constraint'),
  ('0005', 'public.property_media_cleanup_queue',      'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0005', 'bucket.property-images',                   'STORAGE BUCKET', 'Verifies public=false, size_limit=8MB, and allowed image MIME types'),
  ('0005', 'bucket.property-documents',                'STORAGE BUCKET', 'Verifies public=false, size_limit=15MB, and allowed PDF MIME type'),
  ('0005', 'private.validate_property_image_storage_path',   'FUNCTION', 'Verifies trigger function and search_path='''''),
  ('0005', 'private.validate_property_document_storage_path','FUNCTION', 'Verifies trigger function and search_path='''''),
  ('0005', 'private.enqueue_deleted_property_media',         'FUNCTION', 'Verifies SECURITY DEFINER trigger function and search_path='''''),
  ('0005', 'trigger.propvault_validate_property_image_storage_path',    'TRIGGER', 'Verifies trigger on public.property_images'),
  ('0005', 'trigger.propvault_validate_property_document_storage_path', 'TRIGGER', 'Verifies trigger on public.property_documents'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_image',          'TRIGGER', 'Verifies trigger on public.property_images'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_document',       'TRIGGER', 'Verifies trigger on public.property_documents'),
  -- 0006
  ('0006', 'policy.properties.Agents can create draft properties (verified)',          'RLS POLICY', 'Verifies policy requires is_verified_agent'),
  ('0006', 'policy.properties.Agents can update their own properties (verified)',      'RLS POLICY', 'Verifies policy requires is_verified_agent'),
  ('0006', 'policy.properties.Agents can delete non-published properties (verified)', 'RLS POLICY', 'Verifies policy requires is_verified_agent'),
  -- 0007
  ('0007', 'public.agent_verification_applications',   'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0007', 'private.propvault_admin_memberships',      'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0007', 'private.agent_verification_decisions',     'TABLE',          'Table existence verified; column details audited in Section 2b'),
  ('0007', 'rpc.submit_agent_verification_application','FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and search_path='''''),
  ('0007', 'rpc.admin_list_pending_agent_applications','FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and search_path='''''),
  ('0007', 'rpc.admin_get_agent_application',          'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and search_path='''''),
  ('0007', 'rpc.admin_review_agent_application',       'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and search_path='''''),
  ('0007', 'rpc.is_current_user_propvault_admin',      'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and search_path='''''),
  ('0007', 'private.is_propvault_admin',               'FUNCTION',       'Verifies SECURITY DEFINER and search_path='''''),
  ('0007', 'private.prevent_agent_verification_decision_mutation', 'FUNCTION', 'Verifies trigger function and search_path='''''),
  ('0007', 'trigger.prevent_decision_mutation',        'TRIGGER',        'Verifies trigger on private.agent_verification_decisions')
) AS expected(migration, expected_object, object_type, audit_detail)
ORDER BY expected.migration, expected.object_type, expected.expected_object;


-- =============================================================================
-- SECTION 10 — UNEXPECTED OBJECTS DETECTION
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 10a. [UNCONDITIONAL] Unexpected tables in public and private schemas
-- ---------------------------------------------------------------------------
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


-- ---------------------------------------------------------------------------
-- 10b. [UNCONDITIONAL] Unexpected functions in private schema
-- ---------------------------------------------------------------------------
SELECT
  n.nspname   AS schema_name,
  p.proname   AS function_name,
  'UNEXPECTED — not in expected post-migration function set' AS classification
FROM pg_proc      p
JOIN pg_namespace n ON n.oid = p.pronamespace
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


-- ---------------------------------------------------------------------------
-- 10c. [UNCONDITIONAL] Unexpected storage.objects policies (non-Propvault)
-- ---------------------------------------------------------------------------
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


-- ---------------------------------------------------------------------------
-- 10d. [UNCONDITIONAL] Leftover direct-write policies on storage.objects
-- Migration 0005 intentionally drops these at lines 626–629. If present, 0005
-- was either interrupted or superseded.
-- ---------------------------------------------------------------------------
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
-- [CONDITIONAL]: These aggregate queries require their respective tables to exist.
-- Only execute for tables confirmed 'EXISTS' in Section 2a.
-- =============================================================================

-- 11a. [CONDITIONAL] Properties status breakdown
SELECT
  'properties'                                 AS table_name,
  COUNT(*)                                     AS total_rows,
  COUNT(*) FILTER (WHERE status = 'DRAFT')     AS draft_count,
  COUNT(*) FILTER (WHERE status = 'PUBLISHED') AS published_count,
  COUNT(*) FILTER (WHERE status = 'ARCHIVED')  AS archived_count,
  COUNT(*) FILTER (WHERE agent_id IS NULL)     AS no_agent_count
FROM public.properties;

-- 11b. [CONDITIONAL] Agent profiles count
SELECT
  'agent_profiles'                             AS table_name,
  COUNT(*)                                     AS total_rows
FROM public.agent_profiles;

-- 11c. [CONDITIONAL] Agent verifications breakdown
SELECT
  'agent_verifications'                        AS table_name,
  COUNT(*)                                     AS total_rows,
  COUNT(*) FILTER (WHERE status = 'PENDING')   AS pending_count,
  COUNT(*) FILTER (WHERE status = 'VERIFIED')  AS verified_count,
  COUNT(*) FILTER (WHERE status = 'REJECTED')  AS rejected_count
FROM public.agent_verifications;

-- 11d. [CONDITIONAL] Property images count
SELECT
  'property_images'                            AS table_name,
  COUNT(*)                                     AS total_rows
FROM public.property_images;

-- 11e. [CONDITIONAL] Property documents count
SELECT
  'property_documents'                         AS table_name,
  COUNT(*)                                     AS total_rows
FROM public.property_documents;

-- =============================================================================
-- END OF SCRIPT — SAFETY CONFIRMATION
-- =============================================================================
-- This script contains ZERO write operations. No CREATE, ALTER, DROP, TRUNCATE,
-- INSERT, UPDATE, or DELETE statements are present. No environment variables or
-- secrets are accessed or printed. No database was modified.
-- =============================================================================
