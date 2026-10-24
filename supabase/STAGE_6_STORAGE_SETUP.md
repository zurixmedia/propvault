# Stage 6 storage rollout

The Stage 6 migration has not been applied to a Supabase project from this workspace. No live bucket, `storage.objects` policy inventory, Storage behavior, or RLS behavior has been verified. Confirm the intended development project and review its current configuration before applying the migration.

## Preconditions

1. Inspect both `property-images` and `property-documents`. They must be private and have the exact MIME and size settings checked by `0005_property_media_storage.sql`. The migration creates missing buckets and aborts on a mismatch; it does not alter an existing bucket.
2. Review every client-facing policy on `storage.objects`, `public.property_images`, and `public.property_documents`. The migration replaces only recognized Propvault policies with expected commands and predicates. It aborts on an unknown policy. Do not rename or remove an unknown policy to bypass the preflight; review and reconcile it deliberately.
3. Review existing `property_images` and `property_documents` rows. The new path triggers and Storage policies require `<canonical agent UUID>/<canonical property UUID>/<canonical UUID>.(jpg|png|webp|pdf)`. Existing metadata using a different path is not rewritten and will stop preflight. Inventory and approve a precise reconciliation before rollout.
4. The migration does not rewrite or drop existing `visibility` constraints or change rows to `PRIVATE`. Existing rows with a missing/null/unsupported visibility value and any existing visibility check constraint stop preflight for manual review. New values are constrained to `PRIVATE`/`PUBLIC` and default to `PRIVATE`. Review every `PUBLIC` row before rollout.
5. Configure the hosting proxy/request limit to at least 8.25 MiB for image multipart requests and 15.25 MiB for PDF multipart requests. The route caps the complete request body before multipart parsing at the corresponding file limit plus 256 KiB. A proxy should reject larger bodies before they reach the app. The bounded reader avoids parsing unbounded bodies but the runtime can still allocate an individual incoming stream chunk and multipart parsing creates additional in-memory copies.
6. Configure `SUPABASE_SERVICE_ROLE_KEY` only in the server runtime environment. Never prefix it with `NEXT_PUBLIC_`, include it in browser bundles, log it, or configure it in a client environment. The media route fails closed when it is absent. Existing public Supabase URL and publishable key remain client configuration.

## Upload security boundary

The final policy set in `0005` has no authenticated Storage `INSERT`, `UPDATE`, or `DELETE` policies. It also revokes direct authenticated metadata writes on `property_images` and `property_documents`. The API route authenticates the session, requires a verified agent, checks that the agent owns the requested property, derives a canonical random object path, bounds the request, checks the actual file size, sniffs a supported signature, and rejects a conflicting declared MIME type. Only then does it perform Storage and metadata writes with the server-only service role.

Direct authenticated reads remain controlled by the metadata and Storage RLS policies. Private documents stay in private buckets; signed URLs are created with the user's session so Storage RLS authorizes that request. Public document objects require explicit `PUBLIC` visibility, a published property, and verified disclosure. Email confirmation or agent profile completion does not grant agent verification.

Signature sniffing only checks file headers; it is not a complete image/PDF parser or malware scanner. Higher-risk production use should add isolated decoding and malware scanning before upload.

## Recovery and links

- The route records an `UPLOAD_IN_PROGRESS` marker before its privileged write. Cleanup checks whether metadata references that exact object before deleting it. If the process stops after upload, a marker remains for reconciliation. Failed object removal preserves the marker for retry.
- Metadata deletion triggers a cleanup marker; the API removes the exact object and clears the marker only after success. Entries whose property or agent was deleted are not actionable in the editor; an operator must inspect the exact bucket/path, remove that exact object if it exists, and then remove the exact queue row. Do not run broad bucket cleanup.
- Property-media links are five-minute signed bearer URLs. Anyone who obtains a URL can use it until it expires, even if the source record's visibility or authorization changes in the meantime. Avoid logging, sharing, or persisting these URLs. Removing metadata alone does not invalidate an issued link.
- Repository regression tests cover helper behavior and inspect migration/route source. These are unit/static tests; they do not prove Supabase RLS, service-role configuration, bucket behavior, signed URL authorization, or transaction semantics. Validate these in an isolated Supabase development project before rollout. No live database, RLS, or Storage tests were performed for this change.
