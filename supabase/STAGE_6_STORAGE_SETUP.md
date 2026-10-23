# Stage 6 storage rollout

The Stage 6 migration has not been applied to a Supabase project from this workspace. No live bucket, `storage.objects` policy inventory, Storage behavior, or RLS behavior has been verified. Confirm the intended development project and review its current configuration before applying the migration.

## Preconditions

1. Inspect both `property-images` and `property-documents`. They must be private and have the exact MIME and size settings checked by `0005_property_media_storage.sql`. The migration creates missing buckets and aborts on a mismatch; it does not alter an existing bucket.
2. Review every client-facing policy on `storage.objects` and `public.property_documents`. The migration replaces only recognized Propvault policies with expected commands and expression tokens. It aborts on an unknown policy. Do not rename or remove an unknown policy to bypass the preflight; review and reconcile it deliberately.
3. Review existing `property_images` and `property_documents` rows. The new path triggers and Storage policies require `<canonical agent UUID>/<canonical property UUID>/<canonical UUID>.(jpg|png|webp|pdf)`. Existing metadata using a different path will be rejected by writes and may become inaccessible through the new Storage policies. Inventory and plan any path migration before rollout.
4. Existing and future document `visibility` values are normalized/constrained to `PRIVATE` or `PUBLIC`; the default is `PRIVATE`. Review any rows that were explicitly public before exposing them.
5. Configure the hosting proxy/request limit to at least 8.25 MiB for image multipart requests and 15.25 MiB for PDF multipart requests. The route caps the complete request body before multipart parsing at the corresponding file limit plus 256 KiB. A proxy should reject larger bodies before they reach the app. The bounded reader avoids parsing unbounded bodies but the runtime can still allocate an individual incoming stream chunk and multipart parsing creates additional in-memory copies.

## Important upload limitation

The current server route verifies file signatures before using the authenticated user's Supabase session to upload. The same verified agent session also has direct `INSERT` permission on the Storage buckets, so a caller can bypass that route and send a direct Storage request. Storage RLS can constrain ownership, bucket, canonical path, extension, and declared MIME metadata, but the metadata is client-controlled and does not prove the bytes' format. Therefore signature validation is **not guaranteed for every upload** with the current architecture. Do not describe it as enforced until uploads use a server-trusted boundary that cannot be invoked with the same direct client permission. This requires a separately approved architecture change; this migration does not add service-role credentials or weaken ownership checks.

The same session can also directly delete an owned object under the Storage delete policy, without deleting its metadata row. The application routes enqueue recovery markers for metadata-first operations, but direct object deletion can leave a stale metadata row. Review this limitation before enabling direct client Storage access in production.

## Recovery and links

- A failed object cleanup after metadata deletion is recorded in `property_media_cleanup_queue`. The listing editor can retry cleanup for records still associated with that property. Entries whose property or agent was deleted are not actionable in the editor; an operator must inspect the exact bucket/path, remove that exact object if it exists, and then remove the exact queue row. Do not run broad bucket cleanup.
- If an object upload succeeds but its metadata insert fails, the route attempts immediate deletion and records a cleanup row if that fails. If queue insertion also fails, the server log records the failure; an operator must reconcile that exact path using trusted server logs and the Storage dashboard.
- Property-media links are five-minute signed bearer URLs. Anyone who obtains a URL can use it until it expires, even if the source record's visibility or authorization changes in the meantime. Avoid logging, sharing, or persisting these URLs. Revoke exposure by waiting for expiration or removing the object; changing metadata alone does not invalidate an issued link.
- Storage path policies and public published-only conditions have repository-level static checks, but must still be validated in an isolated Supabase development project before rollout. No live database, RLS, or Storage tests were performed for this change.
