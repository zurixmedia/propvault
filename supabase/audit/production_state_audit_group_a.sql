-- =============================================================================
-- PROPVault — Production Database State Audit
-- GROUP A: UNCONDITIONAL SYSTEM CATALOG & PREREQUISITE CHECKS
-- Target: Supabase Production Project "Propvault" (Target ref: ncrbfaecagvmgpvyepvy)
--
-- STRICT SAFETY GUARANTEES:
--   1. READ-ONLY: Contains only SELECT statements querying system catalogs.
--   2. ZERO DATA TABLE QUERIES: Contains ZERO queries reading application or
--      Storage data rows. It queries ONLY PostgreSQL system catalogs (pg_catalog)
--      and information_schema.
--   3. SAFE FOR BATCH EXECUTION: Safe to execute entirely in one go in the
--      Supabase SQL Editor. It will NEVER fail with "relation does not exist"
--      even if application tables, schemas, or storage buckets are missing.
--   4. PREREQUISITE GATEWAY: Outputs readiness status for Group B queries.
--
-- Execution Instructions:
--   - Paste the entire contents of this file into the Supabase SQL Editor and click Run.
--   - Review the output table by table.
--   - Use the results of these prerequisite checks to determine which queries
--     in 'production_state_audit_group_b.sql' are safe to run.
-- =============================================================================


-- SECTION 1 - MIGRATION HISTORY
-- =============================================================================
-- Note: A missing schema_migrations table does NOT imply zero migrations have
-- been applied. Supabase projects initialized via dashboard or early CLI tools
-- frequently lack this table even when migrations 0001-0004 are active.
-- =============================================================================

-- 1a. [UNCONDITIONAL] Check if the Supabase migration history table exists
SELECT
  'supabase_migrations.schema_migrations' AS object_name,
  CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'supabase_migrations'
        AND table_name   = 'schema_migrations'
    ) THEN 'EXISTS'
    ELSE 'MISSING - table does not exist; migration history must be reconstructed'
  END AS status;


-- ---------------------------------------------------------------------------
-- 1b. [UNCONDITIONAL] Inspect columns of supabase_migrations.schema_migrations
-- Returns confirmed columns if the table exists (returns 0 rows if missing).
-- Inspect this output before running Section 1c.
-- ---------------------------------------------------------------------------
SELECT
  column_name,
  data_type,
  ordinal_position
FROM information_schema.columns
WHERE table_schema = 'supabase_migrations'
  AND table_name   = 'schema_migrations'
ORDER BY ordinal_position;


-- =============================================================================
-- SECTION 2 - SCHEMA INVENTORY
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
  n.nspname   AS schema_name,
  t.typname   AS enum_name,
  e.enumlabel AS enum_value,
  e.enumsortorder
FROM pg_type t
JOIN pg_enum e ON t.oid = e.enumtypid
JOIN pg_namespace n ON n.oid = t.typnamespace
WHERE n.nspname IN ('public', 'private')
ORDER BY schema_name, enum_name, e.enumsortorder;


-- ---------------------------------------------------------------------------
-- 2d. [UNCONDITIONAL] Foreign key constraints (pg_constraint catalog query)
-- Directly links referencing and referenced tables and columns via pg_constraint.
-- ---------------------------------------------------------------------------
SELECT
  src_ns.nspname                                    AS source_schema,
  src_cls.relname                                   AS source_table,
  con.conname                                       AS constraint_name,
  src_att.attname                                   AS source_column,
  ref_ns.nspname                                    AS target_schema,
  ref_cls.relname                                   AS target_table,
  ref_att.attname                                   AS target_column,
  CASE con.confdeltype
    WHEN 'a' THEN 'NO ACTION'
    WHEN 'r' THEN 'RESTRICT'
    WHEN 'c' THEN 'CASCADE'
    WHEN 'n' THEN 'SET NULL'
    WHEN 'd' THEN 'SET DEFAULT'
  END                                               AS on_delete,
  CASE con.confupdtype
    WHEN 'a' THEN 'NO ACTION'
    WHEN 'r' THEN 'RESTRICT'
    WHEN 'c' THEN 'CASCADE'
    WHEN 'n' THEN 'SET NULL'
    WHEN 'd' THEN 'SET DEFAULT'
  END                                               AS on_update
FROM pg_constraint con
JOIN pg_class     src_cls ON src_cls.oid = con.conrelid
JOIN pg_namespace src_ns  ON src_ns.oid  = src_cls.relnamespace
JOIN pg_class     ref_cls ON ref_cls.oid = con.confrelid
JOIN pg_namespace ref_ns  ON ref_ns.oid  = ref_cls.relnamespace
JOIN LATERAL unnest(con.conkey)  WITH ORDINALITY AS k(attnum, pos) ON true
JOIN LATERAL unnest(con.confkey) WITH ORDINALITY AS f(attnum, pos) ON k.pos = f.pos
JOIN pg_attribute src_att ON src_att.attrelid = con.conrelid  AND src_att.attnum = k.attnum
JOIN pg_attribute ref_att ON ref_att.attrelid = con.confrelid AND ref_att.attnum = f.attnum
WHERE con.contype = 'f'
  AND src_ns.nspname IN ('public', 'private')
ORDER BY source_schema, source_table, constraint_name, k.pos;


-- ---------------------------------------------------------------------------
-- 2e. [UNCONDITIONAL] Unique constraints (pg_constraint catalog query)
-- Scoped strictly to conrelid and connamespace to prevent cross-table collisions.
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                        AS table_schema,
  c.relname                        AS table_name,
  con.conname                      AS constraint_name,
  array_to_string(
    array_agg(att.attname ORDER BY u.pos),
    ', '
  )                                AS constrained_columns
FROM pg_constraint con
JOIN pg_class c ON c.oid = con.conrelid
JOIN pg_namespace n ON n.oid = con.connamespace
JOIN LATERAL unnest(con.conkey) WITH ORDINALITY AS u(attnum, pos) ON true
JOIN pg_attribute att ON att.attrelid = con.conrelid AND att.attnum = u.attnum
WHERE con.contype = 'u'
  AND n.nspname IN ('public', 'private')
GROUP BY n.nspname, c.relname, con.conname
ORDER BY table_schema, table_name, constraint_name;


-- ---------------------------------------------------------------------------
-- 2f. [UNCONDITIONAL] Check constraints (pg_constraint catalog query)
-- Scoped directly to conrelid to prevent mixing constraints across tables.
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                    AS table_schema,
  c.relname                    AS table_name,
  con.conname                  AS constraint_name,
  pg_get_constraintdef(con.oid) AS constraint_definition
FROM pg_constraint con
JOIN pg_class c ON c.oid = con.conrelid
JOIN pg_namespace n ON n.oid = con.connamespace
WHERE con.contype = 'c'
  AND n.nspname IN ('public', 'private')
ORDER BY table_schema, table_name, constraint_name;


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
  AND indexname NOT LIKE '%_pkey'
  AND indexname NOT LIKE '%_key'
ORDER BY schemaname, tablename, indexname;


-- =============================================================================
-- SECTION 3 - FUNCTION INVENTORY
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


-- ---------------------------------------------------------------------------
-- 3c. [UNCONDITIONAL] Function execution grants, ownership, and privileges
-- Verifies that administrative and private functions do not leak execute rights.
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                                         AS schema_name,
  p.proname                                         AS function_name,
  pg_get_function_identity_arguments(p.oid)         AS argument_types,
  pg_get_userbyid(p.proowner)                       AS owner,
  p.prosecdef                                       AS is_security_definer,
  has_function_privilege('anon', p.oid, 'EXECUTE')  AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  p.proacl                                          AS access_privileges
FROM pg_proc      p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'private')
  AND (
    n.nspname = 'private'
    OR p.proname IN (
      'handle_new_user',
      'submit_agent_verification_application',
      'admin_list_pending_agent_applications',
      'admin_get_agent_application',
      'admin_review_agent_application',
      'is_current_user_propvault_admin'
    )
  )
ORDER BY n.nspname, p.proname;


-- =============================================================================
-- SECTION 4 - TRIGGER INVENTORY
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 4a. [UNCONDITIONAL] All triggers: table, name, timing, event, and function
-- Directly links pg_trigger to pg_class and pg_proc to verify the exact
-- associated function and table.
-- ---------------------------------------------------------------------------
SELECT
  n.nspname                                         AS event_object_schema,
  c.relname                                         AS event_object_table,
  t.tgname                                          AS trigger_name,
  p_ns.nspname                                      AS function_schema,
  p.proname                                         AS function_name,
  CASE t.tgtype & 2 WHEN 2 THEN 'BEFORE' ELSE 'AFTER' END AS action_timing,
  array_to_string(array[
    CASE WHEN t.tgtype & 4 = 4 THEN 'INSERT' END,
    CASE WHEN t.tgtype & 8 = 8 THEN 'DELETE' END,
    CASE WHEN t.tgtype & 16 = 16 THEN 'UPDATE' END
  ], ' OR ')                                        AS event_manipulation,
  CASE t.tgtype & 1 WHEN 1 THEN 'ROW' ELSE 'STATEMENT' END AS action_orientation,
  t.tgenabled                                       AS status_flag
FROM pg_trigger t
JOIN pg_class     c    ON c.oid    = t.tgrelid
JOIN pg_namespace n    ON n.oid    = c.relnamespace
JOIN pg_proc      p    ON p.oid    = t.tgfoid
JOIN pg_namespace p_ns ON p_ns.oid = p.pronamespace
WHERE NOT t.tgisinternal
  AND n.nspname IN ('public', 'private', 'auth')
ORDER BY n.nspname, c.relname, t.tgname;


-- =============================================================================
-- SECTION 5 - RLS AND PERMISSIONS
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 5a. [UNCONDITIONAL] Row Level Security state from pg_class & pg_namespace
-- Inspects relrowsecurity and relforcerowsecurity from pg_class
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
-- 5e. [UNCONDITIONAL] Function execution privileges from information_schema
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


-- ---------------------------------------------------------------------------
-- 5f. [UNCONDITIONAL] Migration 0007 Preflight Write Policy Validation Matrix
-- Individually evaluates all 3 guarded write policies on public.properties (Migration 0006)
-- AND all 12 related-table write policies across the 6 listing child tables (Migration 0007).
-- Explicitly reports structural status (missing policies, command mismatches, role mismatches),
-- heuristic expression pattern detection, and the actual USING and WITH CHECK expressions.
--
-- IMPORTANT SAFETY & VERIFICATION NOTE:
-- Substring detection of '%is_verified_agent%' or '%is_property_agent%' is a diagnostic indicator
-- ONLY and does NOT establish policy equivalence. Full policy equivalence CANNOT be inferred
-- from pattern matching. The operator MUST manually compare the actual USING (qual) and
-- WITH CHECK (with_check) expressions against the exact canonical definitions in:
--   - Migration 0003 (Stage 3 listing child write policies, lines 340-480)
--   - Migration 0006 (Properties verified-agent write policies, lines 6-48)
--   - Migration 0007 (Stage 7 upgraded listing child write policies, lines 200-396)
-- ---------------------------------------------------------------------------
SELECT
  exp.expected_table,
  exp.expected_policy,
  exp.expected_cmd,
  exp.expected_role,
  CASE
    WHEN pol.policyname IS NULL THEN 'MISSING'
    WHEN pol.cmd <> exp.expected_cmd THEN 'DIFFERENT_COMMAND'
    WHEN NOT (pol.roles @> ARRAY[exp.expected_role::name] AND cardinality(pol.roles) = 1) THEN 'DIFFERENT_ROLES'
    ELSE 'STRUCTURAL_MATCH (name, command, and role match; manual comparison of expressions required)'
  END AS structural_status,
  CASE
    WHEN pol.policyname IS NULL THEN 'N/A - policy missing'
    WHEN (coalesce(pol.qual, '') || ' ' || coalesce(pol.with_check, '')) ILIKE '%is_verified_agent%'
      THEN 'Pattern is_verified_agent detected (heuristic indicator only; manual expression review required against migrations 0006/0007)'
    WHEN (coalesce(pol.qual, '') || ' ' || coalesce(pol.with_check, '')) ILIKE '%is_property_agent%'
      THEN 'Pattern is_property_agent detected (heuristic indicator only; manual expression review required against migration 0003)'
    ELSE 'No expected gate pattern detected (manual expression review required against migration 0003)'
  END AS expression_pattern_diagnostic,
  pol.cmd            AS actual_cmd,
  pol.roles          AS actual_roles,
  pol.qual           AS actual_using_expression,
  pol.with_check     AS actual_with_check_expression
FROM (
  VALUES
    -- 3 Property Write Policies (Migration 0006)
    ('properties',           'Agents can create draft properties',             'INSERT', 'authenticated'),
    ('properties',           'Agents can update their own properties',         'UPDATE', 'authenticated'),
    ('properties',           'Agents can delete non-published properties',      'DELETE', 'authenticated'),
    -- 12 Child Table Write Policies (Migration 0003 -> upgraded in Migration 0007)
    ('property_disclosures', 'Agents can create draft disclosures',            'INSERT', 'authenticated'),
    ('property_disclosures', 'Agents can update unverified disclosures',        'UPDATE', 'authenticated'),
    ('property_disclosures', 'Agents can delete draft disclosures',            'DELETE', 'authenticated'),
    ('structural_reports',   'Agents can create structural reports',           'INSERT', 'authenticated'),
    ('structural_reports',   'Agents can update structural reports',           'UPDATE', 'authenticated'),
    ('structural_reports',   'Agents can delete structural reports',           'DELETE', 'authenticated'),
    ('property_issues',      'Agents can manage issues on their properties',   'ALL',    'authenticated'),
    ('builder_records',      'Agents can create builder records',              'INSERT', 'authenticated'),
    ('builder_records',      'Agents can update builder records',              'UPDATE', 'authenticated'),
    ('builder_records',      'Agents can delete builder records',              'DELETE', 'authenticated'),
    ('occupancy_records',    'Agents can manage occupancy records',            'ALL',    'authenticated'),
    ('rental_details',       'Agents can manage rental details',               'ALL',    'authenticated')
) AS exp(expected_table, expected_policy, expected_cmd, expected_role)
LEFT JOIN pg_policies pol
  ON pol.schemaname = 'public'
 AND pol.tablename  = exp.expected_table
 AND pol.policyname = exp.expected_policy
ORDER BY exp.expected_table, exp.expected_policy;


-- ---------------------------------------------------------------------------
-- 5g. [UNCONDITIONAL] Migration 0005 Storage Objects Policy Inventory
-- Audits the 4 active read policies and confirms absence of direct write policies.
-- NOTE: Name and command matching verifies existence only. The full security
-- expressions are returned in using_expression and with_check_expression for manual review.
-- ---------------------------------------------------------------------------
SELECT
  pol.policyname,
  pol.cmd,
  pol.roles,
  CASE
    WHEN pol.policyname IN (
      'Propvault agents can view property images',
      'Propvault agents can view property documents',
      'Propvault public images for published properties',
      'Propvault public documents for verified properties'
    ) AND pol.cmd = 'SELECT'
      THEN 'EXISTS_BY_NAME_AND_CMD (existence-only check; verify expression in using_expression / with_check_expression)'
    WHEN pol.policyname IN (
      'Propvault agents can upload property images',
      'Propvault agents can remove property images',
      'Propvault agents can upload property documents',
      'Propvault agents can remove property documents'
    )
      THEN 'LEFTOVER_WRITE_POLICY - should have been dropped by 0005'
    ELSE 'CUSTOM_OR_UNEXPECTED_STORAGE_POLICY'
  END AS policy_status,
  pol.qual        AS using_expression,
  pol.with_check  AS with_check_expression
FROM pg_policies pol
WHERE pol.schemaname = 'storage'
  AND pol.tablename  = 'objects'
ORDER BY pol.policyname;


-- =============================================================================
-- SECTION 6 - STORAGE INVENTORY
-- =============================================================================
-- NOTE ON STORAGE VALIDATION (MIGRATION 0005):
-- The queries in this section inspect PostgreSQL database rows, path strings,
-- and JSON metadata recorded in PostgreSQL (storage.buckets and storage.objects).
-- They verify database-level consistency against migration 0005 rules.
-- They do NOT verify the physical presence, byte integrity, or binary content
-- of files in the underlying cloud object store (e.g. AWS S3).
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 6a. System Catalog Prerequisites for Supabase Storage Relations & Columns
-- ---------------------------------------------------------------------------

-- Step 1: [UNCONDITIONAL] Verify presence of storage.buckets and storage.objects in system catalog
SELECT
  r.expected_relation,
  CASE
    WHEN to_regclass(r.expected_relation) IS NOT NULL THEN 'PRESENT'
    ELSE 'ABSENT - do not execute queries targeting this relation'
  END AS relation_status,
  c.relkind,
  pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size
FROM (
  VALUES
    ('storage.buckets'),
    ('storage.objects')
) AS r(expected_relation)
LEFT JOIN pg_class c ON c.oid = to_regclass(r.expected_relation);

-- Step 2: [UNCONDITIONAL] Verify all referenced columns in storage.buckets
SELECT
  'storage.buckets columns' AS target,
  CASE
    WHEN to_regclass('storage.buckets') IS NULL THEN 'MISSING_RELATION - storage.buckets absent'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'id') THEN 'MISSING_COLUMN_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'name') THEN 'MISSING_COLUMN_name'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'public') THEN 'MISSING_COLUMN_public'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'file_size_limit') THEN 'MISSING_COLUMN_file_size_limit'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'allowed_mime_types') THEN 'MISSING_COLUMN_allowed_mime_types'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'created_at') THEN 'MISSING_COLUMN_created_at'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'buckets' AND column_name = 'updated_at') THEN 'MISSING_COLUMN_updated_at'
    ELSE 'READY - all referenced storage.buckets columns confirmed'
  END AS status;

-- Step 3: [UNCONDITIONAL] Verify all referenced columns in storage.objects
SELECT
  'storage.objects columns' AS target,
  CASE
    WHEN to_regclass('storage.objects') IS NULL THEN 'MISSING_RELATION - storage.objects absent'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'objects' AND column_name = 'id') THEN 'MISSING_COLUMN_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'objects' AND column_name = 'bucket_id') THEN 'MISSING_COLUMN_bucket_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'objects' AND column_name = 'name') THEN 'MISSING_COLUMN_name'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'objects' AND column_name = 'metadata') THEN 'MISSING_COLUMN_metadata'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'storage' AND table_name = 'objects' AND column_name = 'created_at') THEN 'MISSING_COLUMN_created_at'
    ELSE 'READY - all referenced storage.objects columns confirmed'
  END AS status;


-- 6d. [UNCONDITIONAL] All storage.objects RLS policies
-- Safe unconditionally because it queries the pg_policies system view.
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


-- =============================================================================
-- SECTION 7 - MEDIA DATA INTEGRITY
-- =============================================================================
-- NOTE: Queries in this section audit database rows in public schema tables.
-- They do not verify physical bytes in underlying storage buckets.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 7a. [UNCONDITIONAL] Comprehensive audit of property_documents.visibility
-- Always returns exactly one diagnostic row even if table or column is absent.
-- Evaluates column existence, type, nullability, default, and check constraint.
-- If the exact normalized definition cannot be established, reports NOT VERIFIABLE.
-- ---------------------------------------------------------------------------
SELECT
  'property_documents.visibility' AS target,
  CASE
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = 'property_documents'
    ) THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'property_documents' AND column_name = 'visibility'
    ) THEN 'MISSING_COLUMN'
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'property_documents' AND column_name = 'visibility'
        AND data_type = 'text' AND is_nullable = 'NO' AND column_default = '''PRIVATE''::text'
    ) THEN 'DIFFERENT_COLUMN_DEFINITION'
    WHEN NOT EXISTS (
      SELECT 1 FROM pg_constraint con
      JOIN pg_class cls ON cls.oid = con.conrelid
      JOIN pg_namespace ns ON ns.oid = con.connamespace
      WHERE ns.nspname = 'public' AND cls.relname = 'property_documents'
        AND con.contype = 'c'
        AND con.conname = 'propvault_property_documents_visibility_check'
    ) THEN 'MISSING_CHECK_CONSTRAINT'
    WHEN (
      SELECT pg_get_constraintdef(con.oid)
      FROM pg_constraint con
      JOIN pg_class cls ON cls.oid = con.conrelid
      JOIN pg_namespace ns ON ns.oid = con.connamespace
      WHERE ns.nspname = 'public' AND cls.relname = 'property_documents'
        AND con.contype = 'c'
        AND con.conname = 'propvault_property_documents_visibility_check'
      LIMIT 1
    ) IN (
      'CHECK ((visibility = ANY (ARRAY[''PRIVATE''::text, ''PUBLIC''::text])))',
      'CHECK (visibility = ANY (ARRAY[''PRIVATE''::text, ''PUBLIC''::text]))',
      'CHECK (visibility IN (''PRIVATE'', ''PUBLIC''))'
    ) THEN 'MATCH'
    ELSE 'NOT VERIFIABLE - constraint exists under expected name but deparsed AST requires manual review'
  END AS status,
  (SELECT column_default FROM information_schema.columns WHERE table_schema='public' AND table_name='property_documents' AND column_name='visibility') AS current_default,
  (SELECT is_nullable FROM information_schema.columns WHERE table_schema='public' AND table_name='property_documents' AND column_name='visibility') AS current_nullable,
  (SELECT data_type FROM information_schema.columns WHERE table_schema='public' AND table_name='property_documents' AND column_name='visibility') AS current_type,
  (
    SELECT pg_get_constraintdef(con.oid)
    FROM pg_constraint con
    JOIN pg_class cls ON cls.oid = con.conrelid
    JOIN pg_namespace ns ON ns.oid = con.connamespace
    WHERE ns.nspname = 'public' AND cls.relname = 'property_documents'
      AND con.contype = 'c'
      AND con.conname = 'propvault_property_documents_visibility_check'
    LIMIT 1
  ) AS current_check_constraint_def;


-- 7c. Audit public.property_images: total, matched, orphans & path validation
-- ---------------------------------------------------------------------------

-- Step 1: [UNCONDITIONAL] Verify required tables and columns for property_images audit
SELECT
  'property_images & properties audit prerequisites' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_images')
      THEN 'MISSING_TABLE_property_images'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'properties')
      THEN 'MISSING_TABLE_properties'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_images' AND column_name = 'property_id')
      THEN 'MISSING_COLUMN_property_images.property_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_images' AND column_name = 'storage_path')
      THEN 'MISSING_COLUMN_property_images.storage_path'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'id')
      THEN 'MISSING_COLUMN_properties.id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'agent_id')
      THEN 'MISSING_COLUMN_properties.agent_id'
    ELSE 'READY - all referenced tables and columns confirmed'
  END AS status;

-- 7d. Audit public.property_documents: total, matched, orphans & path validation
-- ---------------------------------------------------------------------------

-- Step 1: [UNCONDITIONAL] Verify required tables and columns for property_documents audit
SELECT
  'property_documents & properties audit prerequisites' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_documents')
      THEN 'MISSING_TABLE_property_documents'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'properties')
      THEN 'MISSING_TABLE_properties'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_documents' AND column_name = 'property_id')
      THEN 'MISSING_COLUMN_property_documents.property_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_documents' AND column_name = 'storage_path')
      THEN 'MISSING_COLUMN_property_documents.storage_path'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'id')
      THEN 'MISSING_COLUMN_properties.id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'agent_id')
      THEN 'MISSING_COLUMN_properties.agent_id'
    ELSE 'READY - all referenced tables and columns confirmed'
  END AS status;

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

-- Step 2: [UNCONDITIONAL] Verify columns (including required bucket_id and reason)
SELECT
  'property_media_cleanup_queue columns' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue')
      THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue' AND column_name = 'bucket_id')
      THEN 'MISSING_COLUMN_bucket_id'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue' AND column_name = 'reason')
      THEN 'MISSING_COLUMN_reason'
    ELSE 'READY - bucket_id and reason columns confirmed'
  END AS status;

-- 7f. property_media_cleanup_queue orphan entry audit
-- ---------------------------------------------------------------------------

-- Step 1: [UNCONDITIONAL] Verify table and required FK columns exist
SELECT
  'public.property_media_cleanup_queue' AS target_table,
  CASE
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue'
    ) THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue' AND column_name = 'property_id'
    ) THEN 'MISSING_COLUMN_property_id'
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'property_media_cleanup_queue' AND column_name = 'agent_id'
    ) THEN 'MISSING_COLUMN_agent_id'
    ELSE 'READY - table and required columns confirmed'
  END AS status;

-- =============================================================================
-- SECTION 8 - AGENT VERIFICATION (MIGRATION 0007)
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
    ELSE 'MISSING - confirmed root cause of PGRST205'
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


-- ---------------------------------------------------------------------------
-- 8j. [UNCONDITIONAL] Check for migration 0007 policy and private table RLS state
-- ---------------------------------------------------------------------------
SELECT
  'public.agent_verification_applications' AS table_name,
  'Agents can view their own verification applications' AS policy_name,
  CASE
    WHEN EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename  = 'agent_verification_applications'
        AND policyname = 'Agents can view their own verification applications'
        AND cmd = 'SELECT'
    ) THEN 'EXISTS_BY_NAME_AND_CMD (existence-only; verify expression in Section 5b)'
    ELSE 'MISSING'
  END AS status;


-- =============================================================================
-- SECTION 9 - SELECTED OBJECT & MIGRATION STATE VERIFICATION MATRIX
-- =============================================================================
-- SECTION 9a: [UNCONDITIONAL CATALOG MATRIX]
-- Evaluates selected key database objects, enums, triggers, RPCs, and security
-- policies from migrations 0001–0007 strictly using PostgreSQL system catalogs
-- (pg_class, pg_proc, pg_type, pg_enum, pg_trigger, pg_policies, information_schema).
-- Contains ZERO references to user or extension data tables (including storage.buckets),
-- guaranteeing statement compilation and execution safety even when relations are absent.
-- Strict status definitions:
--   - 'MATCH'         : All specifically checked properties have been verified.
--   - 'DIFFERENT'     : Object exists, but a specifically checked property differs.
--   - 'MISSING'       : Object is completely absent.
--   - 'NOT VERIFIABLE': Object existence is confirmed, but full definition equivalence
--                       (e.g. all table columns or complete function-body procedural SQL)
--                       is not verified within this query and is audited elsewhere.
-- =============================================================================

SELECT
  expected.migration,
  expected.expected_object,
  expected.object_type,
  CASE
    -- 0001: Enum values check (ordered label comparison in public schema)
    WHEN expected.expected_object = 'public.listing_type' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_type t
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'listing_type'
        ) THEN 'MISSING'
        WHEN (
          SELECT array_agg(e.enumlabel::text ORDER BY e.enumsortorder)
          FROM pg_enum e
          JOIN pg_type t ON t.oid = e.enumtypid
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'listing_type'
        ) = ARRAY['SALE', 'RENT', 'BOTH']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'public.property_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_type t
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'property_status'
        ) THEN 'MISSING'
        WHEN (
          SELECT array_agg(e.enumlabel::text ORDER BY e.enumsortorder)
          FROM pg_enum e
          JOIN pg_type t ON t.oid = e.enumtypid
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'property_status'
        ) = ARRAY['DRAFT', 'PUBLISHED', 'ARCHIVED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'public.disclosure_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_type t
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'disclosure_status'
        ) THEN 'MISSING'
        WHEN (
          SELECT array_agg(e.enumlabel::text ORDER BY e.enumsortorder)
          FROM pg_enum e
          JOIN pg_type t ON t.oid = e.enumtypid
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'disclosure_status'
        ) = ARRAY['DRAFT', 'SUBMITTED', 'VERIFIED', 'REJECTED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'public.issue_severity' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_type t
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'issue_severity'
        ) THEN 'MISSING'
        WHEN (
          SELECT array_agg(e.enumlabel::text ORDER BY e.enumsortorder)
          FROM pg_enum e
          JOIN pg_type t ON t.oid = e.enumtypid
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'issue_severity'
        ) = ARRAY['LOW', 'MEDIUM', 'HIGH', 'CRITICAL']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'public.verification_status' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_type t
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'verification_status'
        ) THEN 'MISSING'
        WHEN (
          SELECT array_agg(e.enumlabel::text ORDER BY e.enumsortorder)
          FROM pg_enum e
          JOIN pg_type t ON t.oid = e.enumtypid
          JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typname = 'verification_status'
        ) = ARRAY['PENDING', 'VERIFIED', 'REJECTED']::text[]
          THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )

    -- 0001: Tables (existence verified; full column/constraint inventory audited in Section 2)
    WHEN expected.expected_object IN (
      'public.profiles', 'public.agent_profiles', 'public.agent_verifications',
      'public.properties', 'public.property_images', 'public.property_disclosures',
      'public.structural_reports', 'public.property_issues', 'public.builder_records',
      'public.occupancy_records', 'public.property_documents', 'public.rental_details'
    ) THEN (
      SELECT CASE
        WHEN to_regclass(expected.expected_object) IS NOT NULL THEN 'NOT VERIFIABLE'
        ELSE 'MISSING'
      END
    )

    -- 0002: Columns on agent_profiles
    WHEN expected.expected_object = 'agent_profiles.display_name' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'agent_profiles'
            AND column_name = 'display_name' AND data_type = 'text'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'agent_profiles'
            AND column_name = 'display_name'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'agent_profiles.avatar_url' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'agent_profiles'
            AND column_name = 'avatar_url' AND data_type = 'text'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'agent_profiles'
            AND column_name = 'avatar_url'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )

    -- 0003: Private schema
    WHEN expected.expected_object = 'private schema' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM information_schema.schemata WHERE schema_name = 'private'
        ) THEN 'MATCH'
        ELSE 'MISSING'
      END
    )

    -- 0003: Functions
    WHEN expected.expected_object IN (
      'private.is_agent_owner',
      'private.is_property_agent',
      'private.is_verified_agent',
      'private.is_public_property',
      'private.has_verified_disclosure',
      'private.can_publish_property'
    ) THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private'
            AND p.proname = replace(expected.expected_object, 'private.', '')
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private'
            AND p.proname = replace(expected.expected_object, 'private.', '')
            AND p.prosecdef = true
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0004: Handle new user trigger function
    WHEN expected.expected_object = 'public.handle_new_user' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public' AND p.proname = 'handle_new_user'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public' AND p.proname = 'handle_new_user'
            AND p.prosecdef = true
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0004: Trigger on auth.users
    WHEN expected.expected_object = 'trigger.on_auth_user_created' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'auth' AND c.relname = 'users'
            AND t.tgname = 'on_auth_user_created'
            AND pn.nspname = 'public' AND p.proname = 'handle_new_user'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'auth' AND c.relname = 'users'
            AND t.tgname = 'on_auth_user_created'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )

    -- 0005: Property documents visibility column & check constraint
    WHEN expected.expected_object = 'property_documents.visibility' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'property_documents'
            AND column_name = 'visibility'
        ) THEN 'MISSING'
        WHEN NOT EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_schema = 'public' AND table_name = 'property_documents'
            AND column_name = 'visibility'
            AND data_type = 'text' AND is_nullable = 'NO' AND column_default = '''PRIVATE''::text'
        ) THEN 'DIFFERENT'
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_constraint con
          JOIN pg_class cls ON cls.oid = con.conrelid
          JOIN pg_namespace ns ON ns.oid = con.connamespace
          WHERE ns.nspname = 'public' AND cls.relname = 'property_documents'
            AND con.contype = 'c'
            AND con.conname = 'propvault_property_documents_visibility_check'
        ) THEN 'DIFFERENT'
        WHEN (
          SELECT pg_get_constraintdef(con.oid)
          FROM pg_constraint con
          JOIN pg_class cls ON cls.oid = con.conrelid
          JOIN pg_namespace ns ON ns.oid = con.connamespace
          WHERE ns.nspname = 'public' AND cls.relname = 'property_documents'
            AND con.contype = 'c'
            AND con.conname = 'propvault_property_documents_visibility_check'
          LIMIT 1
        ) IN (
          'CHECK ((visibility = ANY (ARRAY[''PRIVATE''::text, ''PUBLIC''::text])))',
          'CHECK (visibility = ANY (ARRAY[''PRIVATE''::text, ''PUBLIC''::text]))',
          'CHECK (visibility IN (''PRIVATE'', ''PUBLIC''))'
        ) THEN 'MATCH'
        ELSE 'NOT VERIFIABLE'
      END
    )

    -- 0005: Cleanup queue table
    WHEN expected.expected_object = 'public.property_media_cleanup_queue' THEN (
      SELECT CASE
        WHEN to_regclass('public.property_media_cleanup_queue') IS NOT NULL THEN 'NOT VERIFIABLE'
        ELSE 'MISSING'
      END
    )

-- (Storage bucket row checks moved to conditional Section 9b to guarantee Section 9a is 100% catalog-only)

    -- 0005: Validation and cleanup trigger functions
    WHEN expected.expected_object IN (
      'private.validate_property_image_storage_path',
      'private.validate_property_document_storage_path'
    ) THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private'
            AND p.proname = replace(expected.expected_object, 'private.', '')
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private'
            AND p.proname = replace(expected.expected_object, 'private.', '')
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'private.enqueue_deleted_property_media' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'enqueue_deleted_property_media'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'enqueue_deleted_property_media'
            AND p.prosecdef = true
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0005: Triggers on property_images and property_documents
    WHEN expected.expected_object = 'trigger.propvault_validate_property_image_storage_path' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_images'
            AND t.tgname = 'propvault_validate_property_image_storage_path'
            AND pn.nspname = 'private' AND p.proname = 'validate_property_image_storage_path'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_images'
            AND t.tgname = 'propvault_validate_property_image_storage_path'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'trigger.propvault_validate_property_document_storage_path' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_documents'
            AND t.tgname = 'propvault_validate_property_document_storage_path'
            AND pn.nspname = 'private' AND p.proname = 'validate_property_document_storage_path'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_documents'
            AND t.tgname = 'propvault_validate_property_document_storage_path'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'trigger.propvault_enqueue_deleted_property_image' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_images'
            AND t.tgname = 'propvault_enqueue_deleted_property_image'
            AND pn.nspname = 'private' AND p.proname = 'enqueue_deleted_property_media'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_images'
            AND t.tgname = 'propvault_enqueue_deleted_property_image'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'trigger.propvault_enqueue_deleted_property_document' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_documents'
            AND t.tgname = 'propvault_enqueue_deleted_property_document'
            AND pn.nspname = 'private' AND p.proname = 'enqueue_deleted_property_media'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public' AND c.relname = 'property_documents'
            AND t.tgname = 'propvault_enqueue_deleted_property_document'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )

    -- 0005: Storage Policies (Active Read Policies)
    WHEN expected.expected_object = 'policy.storage.Propvault agents can view property images' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'storage' AND tablename = 'objects'
            AND policyname = 'Propvault agents can view property images'
            AND cmd = 'SELECT'
        ) THEN 'EXISTS - name/command match only; security expression requires manual review via Section 5g/6d'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'policy.storage.Propvault agents can view property documents' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'storage' AND tablename = 'objects'
            AND policyname = 'Propvault agents can view property documents'
            AND cmd = 'SELECT'
        ) THEN 'EXISTS - name/command match only; security expression requires manual review via Section 5g/6d'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'policy.storage.Propvault public images for published properties' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'storage' AND tablename = 'objects'
            AND policyname = 'Propvault public images for published properties'
            AND cmd = 'SELECT'
        ) THEN 'EXISTS - name/command match only; security expression requires manual review via Section 5g/6d'
        ELSE 'MISSING'
      END
    )
    WHEN expected.expected_object = 'policy.storage.Propvault public documents for verified properties' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'storage' AND tablename = 'objects'
            AND policyname = 'Propvault public documents for verified properties'
            AND cmd = 'SELECT'
        ) THEN 'EXISTS - name/command match only; security expression requires manual review via Section 5g/6d'
        ELSE 'MISSING'
      END
    )

    -- 0006: Verified agent write policies on public.properties
    WHEN expected.expected_object = 'policy.properties.Agents can create draft properties' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can create draft properties'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can create draft properties'
            AND cmd = 'INSERT'
            AND roles && ARRAY['authenticated'::name]
            AND (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ILIKE '%is_verified_agent%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'policy.properties.Agents can update their own properties' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can update their own properties'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can update their own properties'
            AND cmd = 'UPDATE'
            AND roles && ARRAY['authenticated'::name]
            AND (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ILIKE '%is_verified_agent%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'policy.properties.Agents can delete non-published properties' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can delete non-published properties'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public' AND tablename = 'properties'
            AND policyname = 'Agents can delete non-published properties'
            AND cmd = 'DELETE'
            AND roles && ARRAY['authenticated'::name]
            AND (coalesce(qual, '') || ' ' || coalesce(with_check, '')) ILIKE '%is_verified_agent%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0007: Tables
    WHEN expected.expected_object IN (
      'public.agent_verification_applications',
      'private.propvault_admin_memberships',
      'private.agent_verification_decisions'
    ) THEN (
      SELECT CASE
        WHEN to_regclass(expected.expected_object) IS NOT NULL THEN 'NOT VERIFIABLE'
        ELSE 'MISSING'
      END
    )

    -- 0007: Public RPCs
    WHEN expected.expected_object IN (
      'rpc.submit_agent_verification_application',
      'rpc.admin_list_pending_agent_applications',
      'rpc.admin_get_agent_application',
      'rpc.admin_review_agent_application',
      'rpc.is_current_user_propvault_admin'
    ) THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public'
            AND p.proname = replace(expected.expected_object, 'rpc.', '')
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public'
            AND p.proname = replace(expected.expected_object, 'rpc.', '')
            AND p.prosecdef = true
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0007: Private Functions
    WHEN expected.expected_object = 'private.is_propvault_admin' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'is_propvault_admin'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'is_propvault_admin'
            AND p.prosecdef = true
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'private.prevent_agent_verification_decision_mutation' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'prevent_agent_verification_decision_mutation'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM pg_proc p
          JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'private' AND p.proname = 'prevent_agent_verification_decision_mutation'
            AND array_to_string(p.proconfig, ',') ILIKE '%search_path=""%'
        ) THEN 'NOT VERIFIABLE'
        ELSE 'DIFFERENT'
      END
    )

    -- 0007: Decision table trigger
    WHEN expected.expected_object = 'trigger.prevent_decision_mutation' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_proc p ON p.oid = t.tgfoid
          JOIN pg_namespace pn ON pn.oid = p.pronamespace
          WHERE n.nspname = 'private' AND c.relname = 'agent_verification_decisions'
            AND t.tgname = 'agent_verification_decisions_append_only'
            AND pn.nspname = 'private' AND p.proname = 'prevent_agent_verification_decision_mutation'
        ) THEN 'MATCH'
        WHEN EXISTS (
          SELECT 1 FROM pg_trigger t
          JOIN pg_class c ON c.oid = t.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'private' AND c.relname = 'agent_verification_decisions'
            AND t.tgname = 'agent_verification_decisions_append_only'
        ) THEN 'DIFFERENT'
        ELSE 'MISSING'
      END
    )

    -- 0007: Policy on public.agent_verification_applications
    WHEN expected.expected_object = 'policy.agent_verification_applications.view_own' THEN (
      SELECT CASE
        WHEN EXISTS (
          SELECT 1 FROM pg_policies
          WHERE schemaname = 'public'
            AND tablename = 'agent_verification_applications'
            AND policyname = 'Agents can view their own verification applications'
            AND cmd = 'SELECT'
        ) THEN 'EXISTS - name/command match only; security expression requires manual review via Section 5b/8j'
        ELSE 'MISSING'
      END
    )

    ELSE 'NOT_EVALUATED'
  END AS status,
  expected.audit_detail
FROM (VALUES
  -- 0001
  ('0001', 'public.listing_type',                      'ENUM',           'Verifies exact enum labels (SALE, RENT, BOTH) in public schema'),
  ('0001', 'public.property_status',                   'ENUM',           'Verifies exact enum labels (DRAFT, PUBLISHED, ARCHIVED) in public schema'),
  ('0001', 'public.disclosure_status',                 'ENUM',           'Verifies exact enum labels (DRAFT, SUBMITTED, VERIFIED, REJECTED) in public schema'),
  ('0001', 'public.issue_severity',                    'ENUM',           'Verifies exact enum labels (LOW, MEDIUM, HIGH, CRITICAL) in public schema'),
  ('0001', 'public.verification_status',               'ENUM',           'Verifies exact enum labels (PENDING, VERIFIED, REJECTED) in public schema'),
  ('0001', 'public.profiles',                          'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.agent_profiles',                    'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.agent_verifications',               'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.properties',                        'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.property_images',                   'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.property_disclosures',              'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.structural_reports',                'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.property_issues',                   'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.builder_records',                   'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.occupancy_records',                 'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.property_documents',                'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  ('0001', 'public.rental_details',                    'TABLE',          'Table existence verified; column and constraint details audited in Section 2b'),
  -- 0002
  ('0002', 'agent_profiles.display_name',              'COLUMN',         'Verifies column exists and data_type is text'),
  ('0002', 'agent_profiles.avatar_url',                'COLUMN',         'Verifies column exists and data_type is text'),
  -- 0003
  ('0003', 'private schema',                           'SCHEMA',         'Verifies schema existence in information_schema.schemata'),
  ('0003', 'private.is_agent_owner',                   'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0003', 'private.is_property_agent',                'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0003', 'private.is_verified_agent',                'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0003', 'private.is_public_property',               'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0003', 'private.has_verified_disclosure',          'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0003', 'private.can_publish_property',             'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  -- 0004
  ('0004', 'public.handle_new_user',                   'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0004', 'trigger.on_auth_user_created',             'TRIGGER',        'Verifies trigger on auth.users executing public.handle_new_user'),
  -- 0005
  ('0005', 'property_documents.visibility',            'COLUMN',         'Verifies text type, NOT NULL, DEFAULT PRIVATE, and check constraint'),
  ('0005', 'public.property_media_cleanup_queue',      'TABLE',          'Table existence verified; column details audited in Section 2b/7e'),

  ('0005', 'private.validate_property_image_storage_path',   'FUNCTION', 'Verifies trigger function and empty search_path; function body audited in Section 3b'),
  ('0005', 'private.validate_property_document_storage_path','FUNCTION', 'Verifies trigger function and empty search_path; function body audited in Section 3b'),
  ('0005', 'private.enqueue_deleted_property_media',         'FUNCTION', 'Verifies SECURITY DEFINER trigger function and empty search_path; function body audited in Section 3b'),
  ('0005', 'trigger.propvault_validate_property_image_storage_path',    'TRIGGER', 'Verifies trigger on public.property_images executing validate_property_image_storage_path'),
  ('0005', 'trigger.propvault_validate_property_document_storage_path', 'TRIGGER', 'Verifies trigger on public.property_documents executing validate_property_document_storage_path'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_image',          'TRIGGER', 'Verifies trigger on public.property_images executing enqueue_deleted_property_media'),
  ('0005', 'trigger.propvault_enqueue_deleted_property_document',       'TRIGGER', 'Verifies trigger on public.property_documents executing enqueue_deleted_property_media'),
  ('0005', 'policy.storage.Propvault agents can view property images',        'RLS POLICY', 'Verifies policy exists on storage.objects with expected command; security expressions must be reviewed in Section 5g/6d'),
  ('0005', 'policy.storage.Propvault agents can view property documents',     'RLS POLICY', 'Verifies policy exists on storage.objects with expected command; security expressions must be reviewed in Section 5g/6d'),
  ('0005', 'policy.storage.Propvault public images for published properties',  'RLS POLICY', 'Verifies policy exists on storage.objects with expected command; security expressions must be reviewed in Section 5g/6d'),
  ('0005', 'policy.storage.Propvault public documents for verified properties','RLS POLICY', 'Verifies policy exists on storage.objects with expected command; security expressions must be reviewed in Section 5g/6d'),
  -- 0006
  ('0006', 'policy.properties.Agents can create draft properties',          'RLS POLICY', 'Verifies INSERT, authenticated role, and is_verified_agent gate; full expression audited in Section 5b'),
  ('0006', 'policy.properties.Agents can update their own properties',      'RLS POLICY', 'Verifies UPDATE, authenticated role, and is_verified_agent gate; full expression audited in Section 5b'),
  ('0006', 'policy.properties.Agents can delete non-published properties', 'RLS POLICY', 'Verifies DELETE, authenticated role, and is_verified_agent gate; full expression audited in Section 5b'),
  -- 0007
  ('0007', 'public.agent_verification_applications',   'TABLE',          'Table existence verified; column details audited in Section 2b/8b'),
  ('0007', 'private.propvault_admin_memberships',      'TABLE',          'Table existence verified; column details audited in Section 2b/8e'),
  ('0007', 'private.agent_verification_decisions',     'TABLE',          'Table existence verified; column details audited in Section 2b/8g'),
  ('0007', 'rpc.submit_agent_verification_application','FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and empty search_path; function body audited in Section 3b'),
  ('0007', 'rpc.admin_list_pending_agent_applications','FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and empty search_path; function body audited in Section 3b'),
  ('0007', 'rpc.admin_get_agent_application',          'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and empty search_path; function body audited in Section 3b'),
  ('0007', 'rpc.admin_review_agent_application',       'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and empty search_path; function body audited in Section 3b'),
  ('0007', 'rpc.is_current_user_propvault_admin',      'FUNCTION',       'Verifies public RPC, SECURITY DEFINER, and empty search_path; function body audited in Section 3b'),
  ('0007', 'private.is_propvault_admin',               'FUNCTION',       'Verifies SECURITY DEFINER and empty search_path; function body audited in Section 3b'),
  ('0007', 'private.prevent_agent_verification_decision_mutation', 'FUNCTION', 'Verifies trigger function and empty search_path; function body audited in Section 3b'),
  ('0007', 'trigger.prevent_decision_mutation',        'TRIGGER',        'Verifies trigger on private.agent_verification_decisions executing prevent_agent_verification_decision_mutation'),
  ('0007', 'policy.agent_verification_applications.view_own', 'RLS POLICY', 'Verifies SELECT policy for agents on agent_verification_applications')
) AS expected(migration, expected_object, object_type, audit_detail)
ORDER BY expected.migration, expected.object_type, expected.expected_object;


-- ---------------------------------------------------------------------------
-- =============================================================================
-- SECTION 10 - UNEXPECTED OBJECTS DETECTION
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 10a. [UNCONDITIONAL] Unexpected tables in public and private schemas
-- Checks schema and table name together to prevent schema misplacement.
-- ---------------------------------------------------------------------------
SELECT
  table_schema,
  table_name,
  'UNEXPECTED - not in expected post-migration schema' AS classification
FROM information_schema.tables
WHERE table_schema IN ('public', 'private')
  AND table_type = 'BASE TABLE'
  AND (table_schema, table_name) NOT IN (
    ('public', 'profiles'),
    ('public', 'agent_profiles'),
    ('public', 'agent_verifications'),
    ('public', 'properties'),
    ('public', 'property_images'),
    ('public', 'property_disclosures'),
    ('public', 'structural_reports'),
    ('public', 'property_issues'),
    ('public', 'builder_records'),
    ('public', 'occupancy_records'),
    ('public', 'property_documents'),
    ('public', 'rental_details'),
    ('public', 'property_media_cleanup_queue'),
    ('public', 'agent_verification_applications'),
    ('private', 'propvault_admin_memberships'),
    ('private', 'agent_verification_decisions')
  )
ORDER BY table_schema, table_name;


-- ---------------------------------------------------------------------------
-- 10b. [UNCONDITIONAL] Unexpected functions in private schema
-- ---------------------------------------------------------------------------
SELECT
  n.nspname   AS schema_name,
  p.proname   AS function_name,
  'UNEXPECTED - not in expected post-migration function set' AS classification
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
  'UNEXPECTED - does not start with ''Propvault'' prefix' AS classification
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
  'UNEXPECTED - this write policy should have been dropped by migration 0005' AS classification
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
-- SECTION 11 - PROPERTY-LEVEL DATA COUNTS
-- =============================================================================
-- Each data count query in this section is preceded by an unconditional catalog
-- check verifying that BOTH the target table and all referenced columns exist.
-- Gated under GROUP B: Run a Step 2 query ONLY if its corresponding Step 1 check
-- returns 'READY'. If any table or column is missing, SKIP that query.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 11a. Properties status breakdown
-- ---------------------------------------------------------------------------
-- Step 1: [UNCONDITIONAL] Verify public.properties and status column exist
SELECT
  'public.properties status column prerequisite' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'properties')
      THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'status')
      THEN 'MISSING_COLUMN_status'
    ELSE 'READY'
  END AS status;

-- 11b. Agent profiles count
-- ---------------------------------------------------------------------------
-- Step 1: [UNCONDITIONAL] Verify public.agent_profiles and display_name, avatar_url columns exist
SELECT
  'public.agent_profiles columns prerequisite' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'agent_profiles')
      THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_profiles' AND column_name = 'display_name')
      THEN 'MISSING_COLUMN_display_name'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_profiles' AND column_name = 'avatar_url')
      THEN 'MISSING_COLUMN_avatar_url'
    ELSE 'READY'
  END AS status;

-- 11c. Agent verifications breakdown
-- ---------------------------------------------------------------------------
-- Step 1: [UNCONDITIONAL] Verify public.agent_verifications and status column exist
SELECT
  'public.agent_verifications status column prerequisite' AS target,
  CASE
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'agent_verifications')
      THEN 'MISSING_TABLE'
    WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_verifications' AND column_name = 'status')
      THEN 'MISSING_COLUMN_status'
    ELSE 'READY'
  END AS status;

-- 11d. Property images count
-- ---------------------------------------------------------------------------
-- Step 1: [UNCONDITIONAL] Verify public.property_images table exists
SELECT
  'public.property_images table prerequisite' AS target,
  CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_images')
      THEN 'READY'
    ELSE 'MISSING_TABLE'
  END AS status;

-- 11e. Property documents count
-- ---------------------------------------------------------------------------
-- Step 1: [UNCONDITIONAL] Verify public.property_documents table exists
SELECT
  'public.property_documents table prerequisite' AS target,
  CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_documents')
      THEN 'READY'
    ELSE 'MISSING_TABLE'
  END AS status;

-- =============================================================================
-- END OF AUDIT SCRIPT
-- =============================================================================
