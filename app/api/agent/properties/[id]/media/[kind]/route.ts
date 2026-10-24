import { randomUUID } from "node:crypto";
import { NextResponse, type NextRequest } from "next/server";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { isValidUuid } from "@/lib/data/properties";
import { createClient } from "@/lib/supabase/server";
import { createMediaStorageAdminClient } from "@/lib/supabase/media-storage-admin";
import { readBoundedRequestBody, RequestBodyTooLargeError } from "@/lib/security/bounded-request-body";
import { reconcileMediaCleanup } from "@/lib/security/media-cleanup";
import { detectMediaType, isDeclaredMediaTypeCompatible, isValidPropertyMediaPath, isWithinMediaLimit, PROPERTY_MEDIA_LIMITS } from "@/lib/security/property-media-path";

export const runtime = "nodejs";

const IMAGE_BUCKET = "property-images";
const DOCUMENT_BUCKET = "property-documents";
const MAX_MULTIPART_OVERHEAD_BYTES = 256 * 1024;

type MediaKind = "image" | "document";

function jsonError(message: string, status: number) {
  return NextResponse.json({ error: message }, { status });
}

function isMediaKind(value: string): value is MediaKind {
  return value === "image" || value === "document";
}

function safeFileName(value: string) {
  const normalized = value.normalize("NFKC").replace(/[^a-zA-Z0-9._ -]/g, "").trim();
  return normalized.slice(0, 120) || "property-document.pdf";
}

async function getAuthorizedListing(propertyId: string, allowCleanup = false) {
  if (!isValidUuid(propertyId)) return { response: jsonError("Property not found.", 404) } as const;

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return { response: jsonError("Sign in to manage property files.", 401) } as const;

  const access = await getAgentDashboardAccess(supabase, user.id);
  if (!access || access.latestVerificationStatus !== "VERIFIED") {
    return { response: jsonError("A verified agent profile is required to manage property files.", 403) } as const;
  }

  const { data: property, error } = await supabase
    .from("properties")
    .select("id, agent_id, status")
    .eq("id", propertyId)
    .eq("agent_id", access.agent.id)
    .maybeSingle();

  if (error) return { response: jsonError("Could not confirm property access.", 500) } as const;
  if (!property) return { response: jsonError("Property not found.", 404) } as const;

  if (property.status === "PUBLISHED" && !allowCleanup) {
    const { data: disclosure, error: disclosureError } = await supabase
      .from("property_disclosures")
      .select("status")
      .eq("property_id", property.id)
      .maybeSingle();
    if (disclosureError) return { response: jsonError("Could not confirm property media permissions.", 500) } as const;
    if (disclosure?.status !== "VERIFIED") return { response: jsonError("Media for this published listing is read-only until its disclosure is verified.", 403) } as const;
  }

  return { supabase, user, agentId: access.agent.id, property } as const;
}

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ id: string; kind: string }> },
) {
  if (request.headers.get("origin") !== request.nextUrl.origin) return jsonError("This request could not be verified.", 403);
  const { id, kind: rawKind } = await params;
  if (!isMediaKind(rawKind) && rawKind !== "cleanup") return jsonError("Unsupported file type.", 404);
  const access = await getAuthorizedListing(id, rawKind === "cleanup");
  if ("response" in access) return access.response;

  if (rawKind === "cleanup") {
    let payload: { mediaId?: unknown };
    try {
      const jsonBytes = await readBoundedRequestBody(request, 4096);
      payload = JSON.parse(new TextDecoder().decode(jsonBytes)) as { mediaId?: unknown };
    } catch {
      return jsonError("The cleanup item could not be identified.", 400);
    }
    if (typeof payload.mediaId !== "string" || !isValidUuid(payload.mediaId)) return jsonError("The cleanup item could not be identified.", 400);

    const { data: cleanup, error: lookupError } = await access.supabase
      .from("property_media_cleanup_queue")
      .select("id, bucket_id, storage_path")
      .eq("id", payload.mediaId)
      .eq("property_id", access.property.id)
      .maybeSingle();
    if (lookupError) return jsonError("Could not load the cleanup item.", 500);
    if (!cleanup || (cleanup.bucket_id !== IMAGE_BUCKET && cleanup.bucket_id !== DOCUMENT_BUCKET)) return jsonError("Cleanup item not found.", 404);
    if (!isValidPropertyMediaPath(cleanup.bucket_id, cleanup.storage_path, access.agentId, access.property.id)) return jsonError("Cleanup item not found.", 404);

    let storageAdmin;
    try {
      storageAdmin = createMediaStorageAdminClient();
    } catch {
      return jsonError("Server-side storage cleanup is not configured.", 503);
    }
    const cleanupResult = await reconcileMediaCleanup({
      hasMetadata: async () => {
        const table = cleanup.bucket_id === IMAGE_BUCKET ? "property_images" : "property_documents";
        const { data, error } = await access.supabase
          .from(table)
          .select("id")
          .eq("property_id", access.property.id)
          .eq("storage_path", cleanup.storage_path)
          .maybeSingle();
        return { exists: Boolean(data), error };
      },
      removeObject: async () => {
        const { error } = await storageAdmin.storage.from(cleanup.bucket_id).remove([cleanup.storage_path]);
        return { error };
      },
      deleteMarker: async () => {
        const { error } = await access.supabase
          .from("property_media_cleanup_queue")
          .delete()
          .eq("id", cleanup.id)
          .eq("property_id", access.property.id);
        return { error };
      },
    });
    if (cleanupResult === "lookup-failed") return jsonError("Could not confirm whether the file is still in use.", 500);
    if (cleanupResult === "object-remove-failed") return jsonError("Storage cleanup could not be completed. Try again later.", 502);
    if (cleanupResult === "marker-delete-failed") return jsonError("The cleanup marker could not be cleared. Retry cleanup.", 502);
    return NextResponse.json({ success: true, objectRemoved: cleanupResult === "object-removed" });
  }

  const contentLength = Number(request.headers.get("content-length"));
  const maximumRequestBytes = PROPERTY_MEDIA_LIMITS[rawKind] + MAX_MULTIPART_OVERHEAD_BYTES;
  if (Number.isFinite(contentLength) && contentLength > maximumRequestBytes) return jsonError("This upload is larger than the allowed file size.", 413);

  const contentTypeHeader = request.headers.get("content-type");
  if (!contentTypeHeader?.toLowerCase().startsWith("multipart/form-data;")) return jsonError("Choose a valid file and try again.", 400);

  let body: Uint8Array;
  try {
    body = await readBoundedRequestBody(request, maximumRequestBytes);
  } catch (caught) {
    if (caught instanceof RequestBodyTooLargeError) return jsonError("This upload is larger than the allowed file size.", 413);
    return jsonError("Choose a valid file and try again.", 400);
  }
  let form: FormData;
  try {
    const multipartBytes = new ArrayBuffer(body.byteLength);
    new Uint8Array(multipartBytes).set(body);
    form = await new Response(multipartBytes, { headers: { "Content-Type": contentTypeHeader } }).formData();
  } catch {
    return jsonError("Choose a valid file and try again.", 400);
  }

  const file = form.get("file");
  if (!(file instanceof File) || file.size === 0) return jsonError("Choose a file to upload.", 400);

  if (!isWithinMediaLimit(rawKind, file.size)) {
    return jsonError(rawKind === "image" ? "Images must be 8 MB or smaller." : "PDFs must be 15 MB or smaller.", 413);
  }
  const bytes = new Uint8Array(await file.arrayBuffer());
  const mediaType = detectMediaType(rawKind, bytes);
  if (!mediaType) return jsonError(rawKind === "image" ? "Use a JPEG, PNG, or WebP image." : "Only PDF files are supported.", 400);
  if (!isDeclaredMediaTypeCompatible(file.type, mediaType)) return jsonError("The file type does not match its contents.", 400);

  const altText = typeof form.get("alt_text") === "string" ? String(form.get("alt_text")).trim().slice(0, 250) : "";
  const documentType = typeof form.get("document_type") === "string" ? String(form.get("document_type")).trim().slice(0, 100) : "";
  if (rawKind === "document" && !documentType) return jsonError("Choose a document category.", 400);
  const documentName = safeFileName(file.name);
  const visibility = form.get("visibility") === "PUBLIC" ? "PUBLIC" : "PRIVATE";

  const bucket = rawKind === "image" ? IMAGE_BUCKET : DOCUMENT_BUCKET;
  const storagePath = `${access.agentId}/${access.property.id}/${randomUUID()}.${mediaType.extension}`;
  if (!isValidPropertyMediaPath(bucket, storagePath, access.agentId, access.property.id)) return jsonError("The file path could not be prepared.", 500);
  let storageAdmin;
  try {
    storageAdmin = createMediaStorageAdminClient();
  } catch {
    return jsonError("Server-side media storage is not configured.", 503);
  }

  // Record the exact path before the privileged write. If the process exits
  // after upload, recovery can remove the orphan; if metadata exists, recovery
  // only clears this marker and preserves the referenced object.
  const { data: cleanupMarker, error: markerError } = await access.supabase
    .from("property_media_cleanup_queue")
    .insert({ property_id: access.property.id, agent_id: access.agentId, bucket_id: bucket, storage_path: storagePath, reason: "UPLOAD_IN_PROGRESS" })
    .select("id")
    .single();
  if (markerError || !cleanupMarker) return jsonError("The upload could not be safely prepared. Please try again.", 503);

  const { error: uploadError } = await storageAdmin.storage.from(bucket).upload(storagePath, bytes, {
    contentType: mediaType.contentType,
    upsert: false,
  });
  if (uploadError) {
    const { error: removeError } = await storageAdmin.storage.from(bucket).remove([storagePath]);
    if (!removeError) {
      await access.supabase.from("property_media_cleanup_queue").delete().eq("id", cleanupMarker.id).eq("property_id", access.property.id);
    }
    return jsonError("The file could not be stored. Please try again.", 502);
  }

  if (rawKind === "image") {
    const { data, error } = await storageAdmin
      .from("property_images")
      .insert({ property_id: access.property.id, storage_path: storagePath, alt_text: altText || null })
      .select("id, alt_text, display_order, created_at")
      .single();
    if (error || !data) {
      const { error: cleanupError } = await storageAdmin.storage.from(bucket).remove([storagePath]);
      if (!cleanupError) {
        await access.supabase.from("property_media_cleanup_queue").delete().eq("id", cleanupMarker.id).eq("property_id", access.property.id);
      }
      return jsonError("The image record could not be saved. Please try again.", 502);
    }
    await access.supabase.from("property_media_cleanup_queue").delete().eq("id", cleanupMarker.id).eq("property_id", access.property.id);
    const { data: signed, error: signError } = await access.supabase.storage.from(bucket).createSignedUrl(storagePath, 300);
    return NextResponse.json({ media: { id: data.id, altText: data.alt_text, displayOrder: data.display_order, createdAt: data.created_at, url: signError ? null : signed?.signedUrl ?? null } }, { status: 201 });
  }

  const { data, error } = await storageAdmin
    .from("property_documents")
    .insert({ property_id: access.property.id, storage_path: storagePath, document_type: documentType, document_name: documentName, visibility })
    .select("id, document_type, document_name, visibility, created_at")
    .single();
  if (error || !data) {
    const { error: cleanupError } = await storageAdmin.storage.from(bucket).remove([storagePath]);
    if (!cleanupError) {
      await access.supabase.from("property_media_cleanup_queue").delete().eq("id", cleanupMarker.id).eq("property_id", access.property.id);
    }
    return jsonError("The document record could not be saved. Please try again.", 502);
  }
  await access.supabase.from("property_media_cleanup_queue").delete().eq("id", cleanupMarker.id).eq("property_id", access.property.id);
  const { data: signed, error: signError } = await access.supabase.storage.from(bucket).createSignedUrl(storagePath, 300);
  return NextResponse.json({ media: { id: data.id, documentType: data.document_type, documentName: data.document_name, visibility: data.visibility, createdAt: data.created_at, url: signError ? null : signed?.signedUrl ?? null } }, { status: 201 });
}

export async function DELETE(
  request: NextRequest,
  { params }: { params: Promise<{ id: string; kind: string }> },
) {
  if (request.headers.get("origin") !== request.nextUrl.origin) return jsonError("This request could not be verified.", 403);
  const { id, kind: rawKind } = await params;
  if (!isMediaKind(rawKind)) return jsonError("Unsupported file type.", 404);
  const access = await getAuthorizedListing(id);
  if ("response" in access) return access.response;

  let payload: { mediaId?: unknown };
  try {
    const jsonBytes = await readBoundedRequestBody(request, 4096);
    payload = JSON.parse(new TextDecoder().decode(jsonBytes)) as { mediaId?: unknown };
  } catch { return jsonError("The file could not be identified.", 400); }
  if (typeof payload.mediaId !== "string" || !isValidUuid(payload.mediaId)) return jsonError("The file could not be identified.", 400);

  const bucket = rawKind === "image" ? IMAGE_BUCKET : DOCUMENT_BUCKET;
  let media: {
    id: string;
    storage_path: string;
    alt_text?: string | null;
    display_order?: number;
    created_at?: string;
    document_type?: string;
    document_name?: string;
    visibility?: "PRIVATE" | "PUBLIC";
  } | null = null;
  if (rawKind === "image") {
    const { data, error } = await access.supabase.from("property_images").select("id, storage_path, alt_text, display_order, created_at").eq("id", payload.mediaId).eq("property_id", access.property.id).maybeSingle();
    if (error) return jsonError("Could not load this file record.", 500);
    media = data;
  } else {
    const { data, error } = await access.supabase.from("property_documents").select("id, storage_path, document_type, document_name, visibility, created_at").eq("id", payload.mediaId).eq("property_id", access.property.id).maybeSingle();
    if (error) return jsonError("Could not load this file record.", 500);
    media = data;
  }
  if (!media) return jsonError("File not found.", 404);
  if (!isValidPropertyMediaPath(bucket, media.storage_path, access.agentId, access.property.id)) {
    return jsonError("File not found.", 404);
  }

  let storageAdmin;
  try {
    storageAdmin = createMediaStorageAdminClient();
  } catch {
    return jsonError("Server-side media storage is not configured.", 503);
  }

  const { data: deletedRow, error: deleteRowError } = rawKind === "image"
    ? await storageAdmin.from("property_images").delete().eq("id", media.id).eq("property_id", access.property.id).select("id").maybeSingle()
    : await storageAdmin.from("property_documents").delete().eq("id", media.id).eq("property_id", access.property.id).select("id").maybeSingle();
  if (deleteRowError || !deletedRow) return jsonError("The file record could not be removed.", 500);
  const { error: deleteObjectError } = await storageAdmin.storage.from(bucket).remove([media.storage_path]);
  if (deleteObjectError) {
    // Keep the metadata deleted and the trigger-created cleanup marker intact.
    // Restoring the row here would leave a retry marker that could later delete
    // the restored row's object and create a dangling metadata record.
    return jsonError("The file record was removed, but its storage object still needs cleanup. Refresh to retry.", 502);
  }
  const { error: queueError } = await access.supabase.from("property_media_cleanup_queue").delete().eq("property_id", access.property.id).eq("bucket_id", bucket).eq("storage_path", media.storage_path);
  if (queueError) return jsonError("The file was removed, but its recovery marker remains. Refresh the page and retry cleanup.", 502);
  return NextResponse.json({ success: true });
}
