-- =============================================================================
-- PROPVault — Production Database State Audit (Consolidated Single Result)
-- GROUP A: CONSOLIDATED SYSTEM CATALOG & PREREQUISITE CHECKS
-- Target: Supabase Production Project "Propvault" (Target ref: ncrbfaecagvmgpvyepvy)
--
-- PURPOSE & ARCHITECTURE:
--   Consolidates all 49 unconditional diagnostic queries from Group A into a
--   SINGLE executable SQL statement that returns exactly one result set.
--   Each row represents one original diagnostic check with columns:
--     1. check_id          (TEXT)  - Unique identifier for the diagnostic check
--     2. check_description (TEXT)  - Human-readable summary of the check
--     3. results           (JSONB) - JSON array containing all rows returned by
--                                    that check (empty array '[]' if 0 rows).
--
-- STRICT SAFETY & BEHAVIORAL GUARANTEES:
--   1. SINGLE STATEMENT: Exactly one SELECT statement combining all checks via UNION ALL.
--   2. ZERO DATA TABLE QUERIES: Queries ONLY system catalogs (pg_catalog, information_schema).
--   3. COMPLETE PRESERVATION: Preserves 100% of the original diagnostic queries,
--      their exact evaluation logic, the e.enumlabel::text array casts, and safeguards.
--   4. EMPTY-RESULT RESILIENT: Empty query results evaluate to '[]'::jsonb rather
--      than dropping the check row.
--   5. READ-ONLY: Contains zero DDL, DML, dynamic SQL, functions, or temporary tables.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Check [1a]: Check if the Supabase migration history table exists
-- ---------------------------------------------------------------------------
SELECT
  '1a'::text AS check_id,
  'Check if the Supabase migration history table exists'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        'supabase_migrations.schema_migrations' AS object_name,
        CASE
          WHEN EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'supabase_migrations'
              AND table_name   = 'schema_migrations'
          ) THEN 'EXISTS'
          ELSE 'MISSING - table does not exist; migration history must be reconstructed'
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [1b]: Inspect columns of supabase_migrations.schema_migrations
-- ---------------------------------------------------------------------------
SELECT
  '1b'::text AS check_id,
  'Inspect columns of supabase_migrations.schema_migrations'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        column_name,
        data_type,
        ordinal_position
      FROM information_schema.columns
      WHERE table_schema = 'supabase_migrations'
        AND table_name   = 'schema_migrations'
      ORDER BY ordinal_position
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2a]: All tables in relevant schemas (public, private)
-- ---------------------------------------------------------------------------
SELECT
  '2a'::text AS check_id,
  'All tables in relevant schemas (public, private)'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        table_schema,
        table_name,
        table_type
      FROM information_schema.tables
      WHERE table_schema IN ('public', 'private', 'auth', 'storage')
      ORDER BY table_schema, table_name
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2b]: Column details for every table in public and private
-- ---------------------------------------------------------------------------
SELECT
  '2b'::text AS check_id,
  'Column details for every table in public and private'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY table_schema, table_name, ordinal_position
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2c]: Enum types and their configured values
-- ---------------------------------------------------------------------------
SELECT
  '2c'::text AS check_id,
  'Enum types and their configured values'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        n.nspname   AS schema_name,
        t.typname   AS enum_name,
        e.enumlabel AS enum_value,
        e.enumsortorder
      FROM pg_type t
      JOIN pg_enum e ON t.oid = e.enumtypid
      JOIN pg_namespace n ON n.oid = t.typnamespace
      WHERE n.nspname IN ('public', 'private')
      ORDER BY schema_name, enum_name, e.enumsortorder
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2d]: Foreign key constraints with source and target relations
-- ---------------------------------------------------------------------------
SELECT
  '2d'::text AS check_id,
  'Foreign key constraints with source and target relations'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY source_schema, source_table, constraint_name, k.pos
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2e]: Unique constraints across all tables
-- ---------------------------------------------------------------------------
SELECT
  '2e'::text AS check_id,
  'Unique constraints across all tables'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY table_schema, table_name, constraint_name
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2f]: Check constraints across all tables
-- ---------------------------------------------------------------------------
SELECT
  '2f'::text AS check_id,
  'Check constraints across all tables'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY table_schema, table_name, constraint_name
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [2g]: Indexes (excluding primary-key & unique constraint indexes)
-- ---------------------------------------------------------------------------
SELECT
  '2g'::text AS check_id,
  'Indexes (excluding primary-key & unique constraint indexes)'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        schemaname,
        tablename,
        indexname,
        indexdef
      FROM pg_indexes
      WHERE schemaname IN ('public', 'private')
        AND indexname NOT LIKE '%_pkey'
        AND indexname NOT LIKE '%_key'
      ORDER BY schemaname, tablename, indexname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [3a]: Functions: signatures, security model, and search paths
-- ---------------------------------------------------------------------------
SELECT
  '3a'::text AS check_id,
  'Functions: signatures, security model, and search paths'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY n.nspname, p.proname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [3b]: Function source definitions for inspection
-- ---------------------------------------------------------------------------
SELECT
  '3b'::text AS check_id,
  'Function source definitions for inspection'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY n.nspname, p.proname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [3c]: Function execution grants, ownership, and privileges
-- ---------------------------------------------------------------------------
SELECT
  '3c'::text AS check_id,
  'Function execution grants, ownership, and privileges'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY n.nspname, p.proname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [4a]: All triggers: table, name, timing, event, and function
-- ---------------------------------------------------------------------------
SELECT
  '4a'::text AS check_id,
  'All triggers: table, name, timing, event, and function'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY n.nspname, c.relname, t.tgname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5a]: Row Level Security state from pg_class & pg_namespace
-- ---------------------------------------------------------------------------
SELECT
  '5a'::text AS check_id,
  'Row Level Security state from pg_class & pg_namespace'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY n.nspname, c.relname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5b]: All RLS policies on public and storage tables
-- ---------------------------------------------------------------------------
SELECT
  '5b'::text AS check_id,
  'All RLS policies on public and storage tables'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY schemaname, tablename, policyname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5c]: Table-level privileges for anon, authenticated, service_role
-- ---------------------------------------------------------------------------
SELECT
  '5c'::text AS check_id,
  'Table-level privileges for anon, authenticated, service_role'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        table_schema,
        table_name,
        grantee,
        privilege_type,
        is_grantable
      FROM information_schema.role_table_grants
      WHERE table_schema IN ('public', 'private', 'storage')
        AND grantee IN ('anon', 'authenticated', 'service_role')
      ORDER BY table_schema, table_name, grantee, privilege_type
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5d]: Column-level privileges (agent_profiles restrictions)
-- ---------------------------------------------------------------------------
SELECT
  '5d'::text AS check_id,
  'Column-level privileges (agent_profiles restrictions)'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        table_schema,
        table_name,
        column_name,
        grantee,
        privilege_type
      FROM information_schema.column_privileges
      WHERE table_schema IN ('public', 'private')
        AND grantee IN ('anon', 'authenticated', 'service_role')
      ORDER BY table_schema, table_name, column_name, grantee, privilege_type
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5e]: Function execution privileges from information_schema
-- ---------------------------------------------------------------------------
SELECT
  '5e'::text AS check_id,
  'Function execution privileges from information_schema'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        routine_schema,
        routine_name,
        grantee,
        privilege_type
      FROM information_schema.role_routine_grants
      WHERE routine_schema IN ('public', 'private')
        AND grantee IN ('anon', 'authenticated', 'service_role', 'PUBLIC')
      ORDER BY routine_schema, routine_name, grantee
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5f]: Migration 0007 Preflight Write Policy Validation Matrix
-- ---------------------------------------------------------------------------
SELECT
  '5f'::text AS check_id,
  'Migration 0007 Preflight Write Policy Validation Matrix'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY exp.expected_table, exp.expected_policy
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [5g]: Migration 0005 Storage Objects Policy Inventory
-- ---------------------------------------------------------------------------
SELECT
  '5g'::text AS check_id,
  'Migration 0005 Storage Objects Policy Inventory'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY pol.policyname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [6a_step1]: Presence of storage.buckets and storage.objects in system catalog
-- ---------------------------------------------------------------------------
SELECT
  '6a_step1'::text AS check_id,
  'Presence of storage.buckets and storage.objects in system catalog'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      LEFT JOIN pg_class c ON c.oid = to_regclass(r.expected_relation)
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [6a_step2]: Verify all referenced columns in storage.buckets
-- ---------------------------------------------------------------------------
SELECT
  '6a_step2'::text AS check_id,
  'Verify all referenced columns in storage.buckets'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [6a_step3]: Verify all referenced columns in storage.objects
-- ---------------------------------------------------------------------------
SELECT
  '6a_step3'::text AS check_id,
  'Verify all referenced columns in storage.objects'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [6d]: All storage.objects RLS policies
-- ---------------------------------------------------------------------------
SELECT
  '6d'::text AS check_id,
  'All storage.objects RLS policies'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY policyname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7a]: Comprehensive audit of property_documents.visibility
-- ---------------------------------------------------------------------------
SELECT
  '7a'::text AS check_id,
  'Comprehensive audit of property_documents.visibility'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        ) AS current_check_constraint_def
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7c_step1]: Required tables and columns for property_images audit
-- ---------------------------------------------------------------------------
SELECT
  '7c_step1'::text AS check_id,
  'Required tables and columns for property_images audit'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7d_step1]: Required tables and columns for property_documents audit
-- ---------------------------------------------------------------------------
SELECT
  '7d_step1'::text AS check_id,
  'Required tables and columns for property_documents audit'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7e_step1]: Check if property_media_cleanup_queue exists
-- ---------------------------------------------------------------------------
SELECT
  '7e_step1'::text AS check_id,
  'Check if property_media_cleanup_queue exists'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        CASE
          WHEN EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'public'
              AND table_name   = 'property_media_cleanup_queue'
          ) THEN 'EXISTS'
          ELSE 'MISSING'
        END AS cleanup_queue_status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7e_step2]: Verify bucket_id and reason columns in property_media_cleanup_queue
-- ---------------------------------------------------------------------------
SELECT
  '7e_step2'::text AS check_id,
  'Verify bucket_id and reason columns in property_media_cleanup_queue'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [7f_step1]: Verify required FK columns in property_media_cleanup_queue
-- ---------------------------------------------------------------------------
SELECT
  '7f_step1'::text AS check_id,
  'Verify required FK columns in property_media_cleanup_queue'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8a]: Check if agent_verification_applications exists
-- ---------------------------------------------------------------------------
SELECT
  '8a'::text AS check_id,
  'Check if agent_verification_applications exists'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        CASE
          WHEN EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'public'
              AND table_name   = 'agent_verification_applications'
          ) THEN 'EXISTS'
          ELSE 'MISSING - confirmed root cause of PGRST205'
        END AS agent_verification_applications_status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8b]: Columns for agent_verification_applications
-- ---------------------------------------------------------------------------
SELECT
  '8b'::text AS check_id,
  'Columns for agent_verification_applications'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        column_name,
        data_type,
        column_default,
        is_nullable
      FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name   = 'agent_verification_applications'
      ORDER BY ordinal_position
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8d]: Check if private.propvault_admin_memberships exists
-- ---------------------------------------------------------------------------
SELECT
  '8d'::text AS check_id,
  'Check if private.propvault_admin_memberships exists'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        CASE
          WHEN EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'private'
              AND table_name   = 'propvault_admin_memberships'
          ) THEN 'EXISTS'
          ELSE 'MISSING'
        END AS propvault_admin_memberships_status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8e_step1]: Columns for private.propvault_admin_memberships
-- ---------------------------------------------------------------------------
SELECT
  '8e_step1'::text AS check_id,
  'Columns for private.propvault_admin_memberships'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        column_name,
        data_type,
        column_default,
        is_nullable
      FROM information_schema.columns
      WHERE table_schema = 'private'
        AND table_name   = 'propvault_admin_memberships'
      ORDER BY ordinal_position
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8f]: Check if private.agent_verification_decisions exists
-- ---------------------------------------------------------------------------
SELECT
  '8f'::text AS check_id,
  'Check if private.agent_verification_decisions exists'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        CASE
          WHEN EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'private'
              AND table_name   = 'agent_verification_decisions'
          ) THEN 'EXISTS'
          ELSE 'MISSING'
        END AS agent_verification_decisions_status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8g_step1]: Columns for private.agent_verification_decisions
-- ---------------------------------------------------------------------------
SELECT
  '8g_step1'::text AS check_id,
  'Columns for private.agent_verification_decisions'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        column_name,
        data_type,
        column_default,
        is_nullable
      FROM information_schema.columns
      WHERE table_schema = 'private'
        AND table_name   = 'agent_verification_decisions'
      ORDER BY ordinal_position
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8h]: Check for all 5 public RPCs from migration 0007
-- ---------------------------------------------------------------------------
SELECT
  '8h'::text AS check_id,
  'Check for all 5 public RPCs from migration 0007'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY expected_rpc
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8i]: Check for private helper functions from migration 0007
-- ---------------------------------------------------------------------------
SELECT
  '8i'::text AS check_id,
  'Check for private helper functions from migration 0007'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY expected_function
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [8j]: Check for migration 0007 policy and private table RLS state
-- ---------------------------------------------------------------------------
SELECT
  '8j'::text AS check_id,
  'Check for migration 0007 policy and private table RLS state'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [9a]: Selected Object & Migration State Verification Matrix (Migrations 0001-0007)
-- ---------------------------------------------------------------------------
SELECT
  '9a'::text AS check_id,
  'Selected Object & Migration State Verification Matrix (Migrations 0001-0007)'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY expected.migration, expected.object_type, expected.expected_object
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [10a]: Unexpected tables in public and private schemas
-- ---------------------------------------------------------------------------
SELECT
  '10a'::text AS check_id,
  'Unexpected tables in public and private schemas'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY table_schema, table_name
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [10b]: Unexpected functions in private schema
-- ---------------------------------------------------------------------------
SELECT
  '10b'::text AS check_id,
  'Unexpected functions in private schema'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY p.proname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [10c]: Unexpected storage.objects policies (non-Propvault)
-- ---------------------------------------------------------------------------
SELECT
  '10c'::text AS check_id,
  'Unexpected storage.objects policies (non-Propvault)'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        policyname,
        cmd,
        roles,
        'UNEXPECTED - does not start with ''Propvault'' prefix' AS classification
      FROM pg_policies
      WHERE schemaname = 'storage'
        AND tablename  = 'objects'
        AND policyname NOT LIKE 'Propvault %'
      ORDER BY policyname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [10d]: Leftover direct-write policies on storage.objects
-- ---------------------------------------------------------------------------
SELECT
  '10d'::text AS check_id,
  'Leftover direct-write policies on storage.objects'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
      ORDER BY policyname
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [11a_step1]: Properties table and status column prerequisite
-- ---------------------------------------------------------------------------
SELECT
  '11a_step1'::text AS check_id,
  'Properties table and status column prerequisite'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        'public.properties status column prerequisite' AS target,
        CASE
          WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'properties')
            THEN 'MISSING_TABLE'
          WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'properties' AND column_name = 'status')
            THEN 'MISSING_COLUMN_status'
          ELSE 'READY'
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [11b_step1]: Agent profiles table and display_name, avatar_url columns prerequisite
-- ---------------------------------------------------------------------------
SELECT
  '11b_step1'::text AS check_id,
  'Agent profiles table and display_name, avatar_url columns prerequisite'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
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
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [11c_step1]: Agent verifications table and status column prerequisite
-- ---------------------------------------------------------------------------
SELECT
  '11c_step1'::text AS check_id,
  'Agent verifications table and status column prerequisite'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        'public.agent_verifications status column prerequisite' AS target,
        CASE
          WHEN NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'agent_verifications')
            THEN 'MISSING_TABLE'
          WHEN NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'agent_verifications' AND column_name = 'status')
            THEN 'MISSING_COLUMN_status'
          ELSE 'READY'
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [11d_step1]: Property images table prerequisite
-- ---------------------------------------------------------------------------
SELECT
  '11d_step1'::text AS check_id,
  'Property images table prerequisite'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        'public.property_images table prerequisite' AS target,
        CASE
          WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_images')
            THEN 'READY'
          ELSE 'MISSING_TABLE'
        END AS status
    ) q
  ) AS results

UNION ALL

-- ---------------------------------------------------------------------------
-- Check [11e_step1]: Property documents table prerequisite
-- ---------------------------------------------------------------------------
SELECT
  '11e_step1'::text AS check_id,
  'Property documents table prerequisite'::text AS check_description,
  (
    SELECT coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb)
    FROM (
      SELECT
        'public.property_documents table prerequisite' AS target,
        CASE
          WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'property_documents')
            THEN 'READY'
          ELSE 'MISSING_TABLE'
        END AS status
    ) q
  ) AS results;
