# Stage 6 storage rollout

The Stage 6 migration has not been applied to a Supabase project from this workspace. No live bucket or `storage.objects` policy inventory was available, and the checked environment references were insufficient to establish separate development and production projects.

Before applying `migrations/0005_property_media_storage.sql`:

1. Confirm the Supabase project is the intended development project and that production uses a separately reviewed deployment path.
2. Inspect the `property-images` and `property-documents` bucket IDs and settings. Both must be private. The migration creates either bucket only when absent and raises an exception instead of overwriting a bucket with different size or MIME settings.
3. Inspect all client-facing policies on `storage.objects`. The migration stops if it finds an existing `anon`, `authenticated`, or `public` policy outside the `Propvault` names. Review and merge policies deliberately rather than dropping an unknown policy.
4. Apply the migration using the repository's normal Supabase migration process. Existing document rows default to `PRIVATE` and must be reviewed before any row is explicitly changed to `PUBLIC`.
5. Confirm uploads use the configured limits: JPEG/PNG/WebP up to 8 MiB and PDF up to 15 MiB. Application routes also inspect file signatures and enforce ownership.

The buckets remain private. Application display uses five-minute signed URLs after the database and storage policies authorize the corresponding public or owner record. Never change either bucket to public as a substitute for applying the policies.
