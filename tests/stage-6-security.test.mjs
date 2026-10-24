import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { detectMediaType, isDeclaredMediaTypeCompatible, isValidPropertyMediaPath, isWithinMediaLimit, PROPERTY_MEDIA_LIMITS } from "../lib/security/property-media-path.ts";
import { readBoundedRequestBody, RequestBodyTooLargeError } from "../lib/security/bounded-request-body.ts";
import { reconcileMediaCleanup } from "../lib/security/media-cleanup.ts";

const agentId = "00112233-4455-6677-8899-aabbccddeeff";
const propertyId = "11112233-4455-6677-8899-aabbccddeeff";
const objectId = "22222222-4455-6677-8899-aabbccddeeff";

test("media paths require canonical IDs, matching owners, and bucket extensions", () => {
  assert.equal(isValidPropertyMediaPath("property-images", `${agentId}/${propertyId}/${objectId}.webp`, agentId, propertyId), true);
  assert.equal(isValidPropertyMediaPath("property-documents", `${agentId}/${propertyId}/${objectId}.pdf`, agentId, propertyId), true);
  assert.equal(isValidPropertyMediaPath("property-images", `${agentId}/${propertyId}/${objectId}.pdf`, agentId, propertyId), false);
  assert.equal(isValidPropertyMediaPath("property-documents", `${agentId}/${propertyId}/${objectId}.png`, agentId, propertyId), false);
  assert.equal(isValidPropertyMediaPath("property-images", `${agentId}/${propertyId}/../${objectId}.jpg`, agentId, propertyId), false);
  assert.equal(isValidPropertyMediaPath("property-images", `${agentId}/${propertyId.toUpperCase()}/${objectId}.jpg`, agentId, propertyId), false);
  assert.equal(isValidPropertyMediaPath("property-images", `${agentId}/${propertyId}/${objectId}.jpg`, "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", propertyId), false);
  assert.equal(isValidPropertyMediaPath("property-images", `not-a-uuid/${propertyId}/${objectId}.jpg`, agentId, propertyId), false);
});

test("file signature detection recognizes only the supported header signatures", () => {
  assert.deepEqual(detectMediaType("image", new Uint8Array([0xff, 0xd8, 0xff, 0x00])), { contentType: "image/jpeg", extension: "jpg" });
  assert.deepEqual(detectMediaType("image", new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10])), { contentType: "image/png", extension: "png" });
  assert.deepEqual(detectMediaType("image", new TextEncoder().encode("RIFF0000WEBP")), { contentType: "image/webp", extension: "webp" });
  assert.deepEqual(detectMediaType("document", new TextEncoder().encode("%PDF-1.7")), { contentType: "application/pdf", extension: "pdf" });
  assert.equal(detectMediaType("image", new TextEncoder().encode("not an image")), null);
  assert.equal(detectMediaType("document", new TextEncoder().encode("not a PDF")), null);
});

test("file validation enforces declared type agreement and per-kind size limits", () => {
  const jpeg = { contentType: "image/jpeg", extension: "jpg" };
  assert.equal(isDeclaredMediaTypeCompatible("image/jpeg", jpeg), true);
  assert.equal(isDeclaredMediaTypeCompatible("IMAGE/JPEG", jpeg), true);
  assert.equal(isDeclaredMediaTypeCompatible("image/png", jpeg), false);
  assert.equal(isDeclaredMediaTypeCompatible("", jpeg), true);
  assert.equal(isWithinMediaLimit("image", PROPERTY_MEDIA_LIMITS.image), true);
  assert.equal(isWithinMediaLimit("image", PROPERTY_MEDIA_LIMITS.image + 1), false);
  assert.equal(isWithinMediaLimit("document", PROPERTY_MEDIA_LIMITS.document), true);
  assert.equal(isWithinMediaLimit("document", 0), false);
  assert.equal(isWithinMediaLimit("document", Number.NaN), false);
});

test("cleanup never removes an object while metadata still references it", async () => {
  let removed = false;
  let markerDeleted = false;
  const result = await reconcileMediaCleanup({
    hasMetadata: async () => ({ exists: true, error: null }),
    removeObject: async () => { removed = true; return { error: null }; },
    deleteMarker: async () => { markerDeleted = true; return { error: null }; },
  });
  assert.equal(result, "referenced-marker-cleared");
  assert.equal(removed, false);
  assert.equal(markerDeleted, true);
});

test("failed cleanup retains its recovery marker", async () => {
  let markerDeleted = false;
  const result = await reconcileMediaCleanup({
    hasMetadata: async () => ({ exists: false, error: null }),
    removeObject: async () => ({ error: new Error("storage unavailable") }),
    deleteMarker: async () => { markerDeleted = true; return { error: null }; },
  });
  assert.equal(result, "object-remove-failed");
  assert.equal(markerDeleted, false);
});

test("bounded request reader accepts the limit and rejects larger streams", async () => {
  const accepted = await readBoundedRequestBody(new Request("http://localhost", { method: "POST", body: "1234" }), 4);
  assert.equal(new TextDecoder().decode(accepted), "1234");

  let cancelled = false;
  const stream = new ReadableStream({
    start(controller) { controller.enqueue(new Uint8Array([1, 2, 3])); controller.enqueue(new Uint8Array([4, 5])); },
    cancel() { cancelled = true; },
  });
  await assert.rejects(readBoundedRequestBody(new Request("http://localhost", { method: "POST", body: stream, duplex: "half" }), 4), RequestBodyTooLargeError);
  assert.equal(cancelled, true);
});

test("migration source retains private defaults and path-bound visibility predicates", async () => {
  const migration = await readFile(new URL("../supabase/migrations/0005_property_media_storage.sql", import.meta.url), "utf8");
  assert.match(migration, /visibility set default 'PRIVATE'/);
  assert.match(migration, /visibility in \('PRIVATE', 'PUBLIC'\)/);
  assert.match(migration, /property_documents\.visibility contains null or unsupported values/);
  assert.doesNotMatch(migration, /update public\.property_documents\s+set visibility/i);
  assert.match(migration, /join public\.property_images pi on pi\.property_id = p\.id[\s\S]*p\.agent_id::text = split_part\(name, '\/', 1\)[\s\S]*p\.id::text = split_part\(name, '\/', 2\)[\s\S]*private\.is_public_property\(p\.id\)/);
  assert.match(migration, /join public\.property_documents pd on pd\.property_id = p\.id[\s\S]*pd\.visibility = 'PUBLIC'[\s\S]*private\.is_public_property\(p\.id\)[\s\S]*private\.has_verified_disclosure\(p\.id\)/);
  assert.match(migration, /drop policy if exists "Propvault public documents for verified properties"/);
  assert.match(migration, /revoke insert, update, delete on table public\.property_images from anon, authenticated/i);
  assert.match(migration, /revoke insert, update, delete on table public\.property_documents from anon, authenticated/i);
  assert.match(migration, /drop policy if exists "Agents can add images to their properties"/);
  assert.match(migration, /drop policy if exists "Agents can manage property documents"/);
  assert.match(migration, /create policy "Agents can view their own property documents"[\s\S]*?for select to authenticated[\s\S]*?private\.is_property_agent/);
  assert.match(migration, /Unrecognized client-facing property_images policy/);
  assert.match(migration, /Unrecognized client-facing property_documents policy/);
  assert.doesNotMatch(migration, /create policy[^;]*to public\s+using\s*\(\s*true\s*\)/i);
});

test("upload route bounds request bodies before parsing multipart data", async () => {
  const route = await readFile(new URL("../app/api/agent/properties/[id]/media/[kind]/route.ts", import.meta.url), "utf8");
  assert.ok(route.indexOf("readBoundedRequestBody(request, maximumRequestBytes)") < route.indexOf("new Response(multipartBytes").valueOf());
  assert.match(route, /detectMediaType\(rawKind, bytes\)/);
  assert.match(route, /isValidPropertyMediaPath\(bucket, storagePath, access\.agentId, access\.property\.id\)/);
  assert.match(route, /isDeclaredMediaTypeCompatible\(file\.type, mediaType\)/);
  assert.match(route, /isWithinMediaLimit\(rawKind, file\.size\)/);
  assert.match(route, /createMediaStorageAdminClient\(\)/);
  assert.match(route, /storageAdmin\.storage\.from\(bucket\)\.upload/);
  assert.doesNotMatch(route, /access\.supabase\.storage\.from\(bucket\)\.upload/);
  assert.match(route, /latestVerificationStatus !== "VERIFIED"/);
  assert.match(route, /\.eq\("agent_id", access\.agent\.id\)/);
});

test("migration and delete route preserve retry markers on storage failure", async () => {
  const migration = await readFile(new URL("../supabase/migrations/0005_property_media_storage.sql", import.meta.url), "utf8");
  const route = await readFile(new URL("../app/api/agent/properties/[id]/media/[kind]/route.ts", import.meta.url), "utf8");
  assert.match(migration, /create table if not exists public\.property_media_cleanup_queue/);
  assert.match(migration, /on conflict \(bucket_id, storage_path\) do nothing/);
  assert.match(migration, /drop policy if exists "Propvault agents can upload property images"/);
  assert.match(migration, /Unrecognized client-facing storage\.objects policy/);
  assert.match(route, /if \(deleteObjectError\)/);
  assert.doesNotMatch(route, /mediaId: media\.id,[\s\S]*\.insert\(/);
  assert.match(route, /isValidPropertyMediaPath\(bucket, media\.storage_path, access\.agentId, access\.property\.id\)/);
});

test("upload and delete authorization precedes privileged object operations", async () => {
  const route = await readFile(new URL("../app/api/agent/properties/[id]/media/[kind]/route.ts", import.meta.url), "utf8");
  assert.match(route, /auth\.getUser\(\)/);
  assert.match(route, /latestVerificationStatus !== "VERIFIED"/);
  assert.match(route, /\.eq\("agent_id", access\.agent\.id\)/);
  assert.match(route, /request\.headers\.get\("origin"\) !== request\.nextUrl\.origin/);
  assert.ok(route.indexOf("isValidPropertyMediaPath(bucket, media.storage_path") < route.indexOf("storageAdmin.from(\"property_images\").delete"));
  assert.match(route, /await access\.supabase[\s\S]*property_media_cleanup_queue[\s\S]*UPLOAD_IN_PROGRESS/);
});

test("server-only service credentials are never named as public variables", async () => {
  const helper = await readFile(new URL("../lib/supabase/media-storage-admin.ts", import.meta.url), "utf8");
  assert.match(helper, /^import "server-only";/);
  assert.match(helper, /process\.env\.SUPABASE_SERVICE_ROLE_KEY/);
  assert.doesNotMatch(helper, /NEXT_PUBLIC_SUPABASE_SERVICE_ROLE_KEY/);
});
