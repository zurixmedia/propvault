import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { detectMediaType, isValidPropertyMediaPath } from "../lib/security/property-media-path.ts";
import { readBoundedRequestBody, RequestBodyTooLargeError } from "../lib/security/bounded-request-body.ts";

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
  assert.match(migration, /join public\.property_images pi on pi\.property_id = p\.id[\s\S]*p\.agent_id::text = split_part\(name, '\/', 1\)[\s\S]*p\.id::text = split_part\(name, '\/', 2\)[\s\S]*private\.is_public_property\(p\.id\)/);
  assert.match(migration, /join public\.property_documents pd on pd\.property_id = p\.id[\s\S]*pd\.visibility = 'PUBLIC'[\s\S]*private\.is_public_property\(p\.id\)[\s\S]*private\.has_verified_disclosure\(p\.id\)/);
  assert.match(migration, /drop policy if exists "Propvault public documents for verified properties"/);
  assert.doesNotMatch(migration, /create policy[^;]*to public\s+using\s*\(\s*true\s*\)/i);
});

test("upload route bounds request bodies before parsing multipart data", async () => {
  const route = await readFile(new URL("../app/api/agent/properties/[id]/media/[kind]/route.ts", import.meta.url), "utf8");
  assert.ok(route.indexOf("readBoundedRequestBody(request, maximumRequestBytes)") < route.indexOf("new Response(multipartBytes").valueOf());
  assert.match(route, /detectMediaType\(rawKind, bytes\)/);
  assert.match(route, /isValidPropertyMediaPath\(bucket, storagePath, access\.agentId, access\.property\.id\)/);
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
});
