-- =============================================================================
-- PROPVault — Production Database State Audit
-- GROUP B: CONDITIONAL DATA-ROW QUERIES
-- Target: Supabase Production Project "Propvault" (Target ref: ncrbfaecagvmgpvyepvy)
--
-- IMPORTANT EXECUTION WARNING:
--   DO NOT EXECUTE THIS ENTIRE SCRIPT AT ONCE IN THE SUPABASE SQL EDITOR!
--   Comments do NOT prevent execution when clicking "Run" on the full file.
--   Running all queries simultaneously will abort at the first missing relation
--   (e.g., relation "supabase_migrations.schema_migrations" does not exist).
--
-- EXECUTION INSTRUCTIONS:
--   1. Run 'production_state_audit_group_a.sql' first.
--   2. Review the Group A diagnostic results.
--   3. In the Supabase SQL Editor, highlight and run ONLY the specific query or
--      sub-section below whose prerequisite in Group A was confirmed 'READY'
--      (or 'PRESENT' / 'EXISTS').
--   4. If any prerequisite reports MISSING or incomplete columns, DO NOT execute
--      that query.
-- =============================================================================


-- =============================================================================
-- SUB-SECTION: 1c
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 1a returns 'EXISTS' AND Section 1b confirms columns 'version', 'name', 'inserted_at' exist.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- ---------------------------------------------------------------------------
-- 1c. [CONDITIONAL] Retrieve recorded migration versions
-- PREREQUISITE: Run ONLY if Section 1a returns 'EXISTS' AND Section 1b confirms
-- the columns 'version', 'name', and 'inserted_at' exist.
-- If Section 1a returns 'MISSING' or column definitions differ, SKIP this query.
-- Note: A missing history table does NOT imply migrations were never applied.
-- ---------------------------------------------------------------------------
SELECT
  version,
  name,
  inserted_at
FROM supabase_migrations.schema_migrations
ORDER BY version ASC;


-- =============================================================================
-- SUB-SECTION: 6b_6c
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisites: Section 6a Step 1 confirms 'storage.buckets' is 'PRESENT' AND Section 6a Step 2 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- ---------------------------------------------------------------------------
-- 6b. [CONDITIONAL] Config for property-images and property-documents buckets
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.buckets is 'PRESENT'.
--   2. Section 6a Step 2 returns 'READY - all referenced storage.buckets columns confirmed'.
-- If either prerequisite fails or is MISSING, SKIP this query entirely.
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
-- 6c. [CONDITIONAL] List all storage buckets (to detect unexpected ones)
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.buckets is 'PRESENT'.
--   2. Section 6a Step 2 returns 'READY - all referenced storage.buckets columns confirmed'.
-- If either prerequisite fails or is MISSING, SKIP this query entirely.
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


-- =============================================================================
-- SUB-SECTION: 6e_6f_6g
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisites: Section 6a Step 1 confirms 'storage.objects' is 'PRESENT' AND Section 6a Step 3 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- ---------------------------------------------------------------------------
-- 6e. [CONDITIONAL] Storage object counts & aggregate size (resilient to NULL/malformed)
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.objects is 'PRESENT'.
--   2. Section 6a Step 3 returns 'READY - all referenced storage.objects columns confirmed'.
-- If either prerequisite fails or any referenced column is missing, SKIP this query entirely.
-- Protected with 18-digit numeric regex to prevent syntax casting errors and bigint overflow.
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  COUNT(*)                        AS total_objects,
  SUM(
    CASE
      WHEN metadata->>'size' ~ '^[0-9]{1,18}$' THEN (metadata->>'size')::bigint
      ELSE 0
    END
  )                               AS total_bytes,
  COUNT(*) FILTER (
    WHERE metadata IS NULL
       OR metadata->>'size' IS NULL
       OR metadata->>'size' !~ '^[0-9]{1,18}$'
  )                               AS malformed_or_missing_size_count,
  COUNT(*) FILTER (
    WHERE metadata IS NULL
       OR metadata->>'mimetype' IS NULL
  )                               AS missing_mime_count,
  MIN(created_at)                 AS oldest_object,
  MAX(created_at)                 AS newest_object
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
GROUP BY bucket_id
ORDER BY bucket_id;


-- ---------------------------------------------------------------------------
-- 6f. [CONDITIONAL] Sample of 50 storage objects with strict 0005 validation
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.objects is 'PRESENT'.
--   2. Section 6a Step 3 returns 'READY - all referenced storage.objects columns confirmed'.
-- If either prerequisite fails or any referenced column is missing, SKIP this query entirely.
-- Evaluates path regex, allowed MIME types, and size boundaries per migration 0005.
-- ---------------------------------------------------------------------------
SELECT
  id,
  bucket_id,
  name,
  metadata->>'mimetype' AS mime_type,
  CASE
    WHEN metadata->>'size' ~ '^[0-9]{1,18}$' THEN (metadata->>'size')::bigint
    ELSE NULL
  END                   AS size_bytes,
  -- Migration 0005 Path Structure Check
  CASE
    WHEN name IS NULL THEN 'INVALID: NULL path'
    WHEN bucket_id = 'property-images'
     AND name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      THEN 'VALID'
    WHEN bucket_id = 'property-documents'
     AND name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      THEN 'VALID'
    ELSE 'INVALID: path structure or extension violates 0005 regex'
  END                   AS path_validation,
  -- Migration 0005 MIME Type Check
  CASE
    WHEN metadata IS NULL OR metadata->>'mimetype' IS NULL THEN 'INVALID: NULL mime'
    WHEN bucket_id = 'property-images'
     AND metadata->>'mimetype' IN ('image/jpeg', 'image/png', 'image/webp')
      THEN 'VALID'
    WHEN bucket_id = 'property-documents'
     AND metadata->>'mimetype' = 'application/pdf'
      THEN 'VALID'
    ELSE 'INVALID: mime type not allowed by 0005'
  END                   AS mime_validation,
  -- Migration 0005 Size Limit Check
  CASE
    WHEN metadata IS NULL OR metadata->>'size' IS NULL OR metadata->>'size' !~ '^[0-9]{1,18}$' THEN 'INVALID: missing or malformed size'
    WHEN bucket_id = 'property-images' AND (metadata->>'size')::bigint <= 8388608 THEN 'VALID'
    WHEN bucket_id = 'property-documents' AND (metadata->>'size')::bigint <= 15728640 THEN 'VALID'
    ELSE 'INVALID: exceeds 0005 file size limit'
  END                   AS size_validation,
  created_at
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
ORDER BY created_at DESC
LIMIT 50;


-- ---------------------------------------------------------------------------
-- 6g. [CONDITIONAL] Count of storage objects failing migration 0005 checks
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.objects is 'PRESENT'.
--   2. Section 6a Step 3 returns 'READY - all referenced storage.objects columns confirmed'.
-- If either prerequisite fails or any referenced column is missing, SKIP this query entirely.
-- Fully counts NULLs as invalid and uses sequential short-circuiting CASE to prevent cast errors.
-- ---------------------------------------------------------------------------
SELECT
  bucket_id,
  COUNT(*)                               AS total_objects,
  COUNT(*) FILTER (
    WHERE name IS NULL
       OR (
         bucket_id = 'property-images'
         AND name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
       )
       OR (
         bucket_id = 'property-documents'
         AND name !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
       )
  )                                      AS invalid_or_null_path_count,
  COUNT(*) FILTER (
    WHERE metadata IS NULL
       OR metadata->>'mimetype' IS NULL
       OR (
         bucket_id = 'property-images'
         AND metadata->>'mimetype' NOT IN ('image/jpeg', 'image/png', 'image/webp')
       )
       OR (
         bucket_id = 'property-documents'
         AND metadata->>'mimetype' <> 'application/pdf'
       )
  )                                      AS invalid_or_null_mime_count,
  COUNT(*) FILTER (
    WHERE CASE
      WHEN metadata IS NULL OR metadata->>'size' IS NULL THEN true
      WHEN metadata->>'size' !~ '^[0-9]{1,18}$' THEN true
      WHEN bucket_id = 'property-images' AND (metadata->>'size')::bigint > 8388608 THEN true
      WHEN bucket_id = 'property-documents' AND (metadata->>'size')::bigint > 15728640 THEN true
      ELSE false
    END
  )                                      AS invalid_or_oversize_count
FROM storage.objects
WHERE bucket_id IN ('property-images', 'property-documents')
GROUP BY bucket_id
ORDER BY bucket_id;


-- =============================================================================
-- SUB-SECTION: 7b
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 7a status is NOT IN ('MISSING_TABLE', 'MISSING_COLUMN').
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- ---------------------------------------------------------------------------
-- 7b. [CONDITIONAL] Value distribution of property_documents.visibility
-- PREREQUISITE: Run ONLY if Section 7a returned status NOT IN ('MISSING_TABLE', 'MISSING_COLUMN').
-- If table or column is MISSING, skipping this query is expected.
-- ---------------------------------------------------------------------------
SELECT
  visibility,
  COUNT(*) AS row_count
FROM public.property_documents
GROUP BY visibility
ORDER BY visibility NULLS FIRST;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 7c_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 7c Step 1 returns 'READY - all referenced tables and columns confirmed'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Audit property_images records
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY - all referenced tables and columns confirmed'.
-- If Step 1 reports missing tables or columns, SKIP this query entirely.
SELECT
  COUNT(*) AS total_image_records,
  COUNT(*) FILTER (WHERE p.id IS NOT NULL) AS records_with_matching_property,
  COUNT(*) FILTER (WHERE p.id IS NULL)     AS records_without_matching_property, -- ORPHANS
  COUNT(*) FILTER (
    WHERE pi.storage_path IS NULL
       OR pi.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
  ) AS invalid_or_null_storage_paths,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL AND p.agent_id IS NULL
  ) AS property_missing_agent,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL
      AND (
        pi.storage_path IS NULL
        OR p.agent_id IS NULL
        OR split_part(pi.storage_path, '/', 1) <> p.agent_id::text
        OR split_part(pi.storage_path, '/', 2) <> pi.property_id::text
      )
  ) AS agent_property_path_mismatches,
  COUNT(*) FILTER (
    WHERE pi.storage_path IS NOT NULL
      AND pi.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$'
      AND p.id IS NOT NULL
      AND p.agent_id IS NOT NULL
      AND split_part(pi.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pi.storage_path, '/', 2) = pi.property_id::text
  ) AS fully_compliant_records
FROM public.property_images pi
LEFT JOIN public.properties p ON p.id = pi.property_id;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 7d_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 7d Step 1 returns 'READY - all referenced tables and columns confirmed'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Audit property_documents records
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY - all referenced tables and columns confirmed'.
-- If Step 1 reports missing tables or columns, SKIP this query entirely.
SELECT
  COUNT(*) AS total_document_records,
  COUNT(*) FILTER (WHERE p.id IS NOT NULL) AS records_with_matching_property,
  COUNT(*) FILTER (WHERE p.id IS NULL)     AS records_without_matching_property, -- ORPHANS
  COUNT(*) FILTER (
    WHERE pd.storage_path IS NULL
       OR pd.storage_path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
  ) AS invalid_or_null_storage_paths,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL AND p.agent_id IS NULL
  ) AS property_missing_agent,
  COUNT(*) FILTER (
    WHERE p.id IS NOT NULL
      AND (
        pd.storage_path IS NULL
        OR p.agent_id IS NULL
        OR split_part(pd.storage_path, '/', 1) <> p.agent_id::text
        OR split_part(pd.storage_path, '/', 2) <> pd.property_id::text
      )
  ) AS agent_property_path_mismatches,
  COUNT(*) FILTER (
    WHERE pd.storage_path IS NOT NULL
      AND pd.storage_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.pdf$'
      AND p.id IS NOT NULL
      AND p.agent_id IS NOT NULL
      AND split_part(pd.storage_path, '/', 1) = p.agent_id::text
      AND split_part(pd.storage_path, '/', 2) = pd.property_id::text
  ) AS fully_compliant_records
FROM public.property_documents pd
LEFT JOIN public.properties p ON p.id = pd.property_id;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 7e_step3
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisites: Section 7e Step 1 returns 'EXISTS' AND Section 7e Step 2 returns 'READY - bucket_id and reason columns confirmed'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 3: [CONDITIONAL] Record count by bucket and reason
-- PREREQUISITES:
--   1. Step 1 returns 'EXISTS'.
--   2. Step 2 returns 'READY - bucket_id and reason columns confirmed'.
-- If Step 1 reports MISSING or Step 2 reports missing columns, SKIP this query entirely.
SELECT
  bucket_id,
  reason,
  COUNT(*) AS record_count
FROM public.property_media_cleanup_queue
GROUP BY bucket_id, reason
ORDER BY bucket_id, reason;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 7f_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 7f Step 1 returns 'READY - table and required columns confirmed'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Check for orphaned cleanup queue entries
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY - table and required columns confirmed'.
-- If Step 1 returns MISSING_TABLE or missing column, SKIP this query.
SELECT
  COUNT(*) FILTER (WHERE property_id IS NULL) AS orphaned_property_fk,
  COUNT(*) FILTER (WHERE agent_id    IS NULL) AS orphaned_agent_fk,
  COUNT(*)                                    AS total_entries
FROM public.property_media_cleanup_queue;


-- =============================================================================
-- SUB-SECTION: 8c
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 8a returns 'EXISTS'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- 8c. [CONDITIONAL] Application count (no applicant PII exposed)
-- PREREQUISITE: Run ONLY if Section 8a returns 'EXISTS'.
-- ---------------------------------------------------------------------------
SELECT
  COUNT(*) AS total_applications
FROM public.agent_verification_applications;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 8e_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 8d returns 'EXISTS'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Count of admin memberships (no PII exposed)
-- PREREQUISITE: Run ONLY if Section 8d returns 'EXISTS'.
-- NOTE: Migration 0007 defines admin membership solely by presence of row
-- (no status or is_active column exists in private.propvault_admin_memberships).
SELECT COUNT(*) AS total_admin_memberships
FROM private.propvault_admin_memberships;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 8g_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 8f returns 'EXISTS'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Count of recorded decisions (no PII exposed)
-- PREREQUISITE: Run ONLY if Section 8f returns 'EXISTS'.
SELECT COUNT(*) AS total_decisions
FROM private.agent_verification_decisions;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 9b
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisites: Section 6a Step 1 confirms 'storage.buckets' is 'PRESENT' AND Section 6a Step 2 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- 9b. [CONDITIONAL] Storage Buckets Configuration Matrix
-- PREREQUISITES:
--   1. Section 6a Step 1 confirms storage.buckets is 'PRESENT'.
--   2. Section 6a Step 2 returns 'READY - all referenced storage.buckets columns confirmed'.
-- If storage.buckets is absent or columns differ, SKIP this query entirely.
-- Separated from Section 9a to prevent unresolved-relation parse errors.
-- ---------------------------------------------------------------------------
SELECT
  expected.migration,
  expected.expected_object,
  expected.object_type,
  CASE
    WHEN expected.expected_object = 'bucket.property-images' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM storage.buckets WHERE id = 'property-images'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM storage.buckets
          WHERE id = 'property-images'
            AND public = false
            AND file_size_limit = 8388608
            AND allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    WHEN expected.expected_object = 'bucket.property-documents' THEN (
      SELECT CASE
        WHEN NOT EXISTS (
          SELECT 1 FROM storage.buckets WHERE id = 'property-documents'
        ) THEN 'MISSING'
        WHEN EXISTS (
          SELECT 1 FROM storage.buckets
          WHERE id = 'property-documents'
            AND public = false
            AND file_size_limit = 15728640
            AND allowed_mime_types = ARRAY['application/pdf']::text[]
        ) THEN 'MATCH'
        ELSE 'DIFFERENT'
      END
    )
    ELSE 'NOT_EVALUATED'
  END AS status,
  expected.audit_detail
FROM (VALUES
  ('0005', 'bucket.property-images',    'STORAGE BUCKET', 'Verifies public=false, size_limit=8MB, and allowed image MIME types in storage.buckets'),
  ('0005', 'bucket.property-documents', 'STORAGE BUCKET', 'Verifies public=false, size_limit=15MB, and allowed PDF MIME type in storage.buckets')
) AS expected(migration, expected_object, object_type, audit_detail)
ORDER BY expected.expected_object;


-- =============================================================================
-- SUB-SECTION: 11a_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 11a Step 1 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Properties status breakdown
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY'. If missing, SKIP this query.
SELECT
  status,
  COUNT(*) AS count
FROM public.properties
GROUP BY status
ORDER BY status;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 11b_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 11b Step 1 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Agent profiles count
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY'. If missing, SKIP this query.
SELECT
  COUNT(*)                                            AS total_agent_profiles,
  COUNT(*) FILTER (WHERE display_name IS NOT NULL)    AS with_display_name,
  COUNT(*) FILTER (WHERE avatar_url   IS NOT NULL)    AS with_avatar_url
FROM public.agent_profiles;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 11c_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 11c Step 1 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Agent verifications breakdown
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY'. If missing, SKIP this query.
SELECT
  status,
  COUNT(*) AS count
FROM public.agent_verifications
GROUP BY status
ORDER BY status;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 11d_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 11d Step 1 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Property images count
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY'. If missing, SKIP this query.
SELECT
  COUNT(*) AS total_images
FROM public.property_images;


-- ---------------------------------------------------------------------------


-- =============================================================================
-- SUB-SECTION: 11e_step2
-- PREREQUISITE CHECK REQUIRED:
--   >> Prerequisite: Section 11e Step 1 returns 'READY'.
--   >> If prerequisite failed or relation is missing: DO NOT RUN THIS BLOCK.
-- =============================================================================
-- Step 2: [CONDITIONAL] Property documents count
-- PREREQUISITE: Run ONLY if Step 1 returns 'READY'. If missing, SKIP this query.
SELECT
  COUNT(*) AS total_documents
FROM public.property_documents;

-- END OF GROUP B QUERIES
