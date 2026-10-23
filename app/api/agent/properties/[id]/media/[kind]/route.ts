import { randomUUID } from "node:crypto";
import { NextResponse, type NextRequest } from "next/server";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { isValidUuid } from "@/lib/data/properties";
import { createClient } from "@/lib/supabase/server";

export const runtime = "nodejs";

const IMAGE_BUCKET = "property-images";
const DOCUMENT_BUCKET = "property-documents";
const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
const MAX_DOCUMENT_BYTES = 15 * 1024 * 1024;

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

async function getAuthorizedListing(propertyId: string) {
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

  if (property.status === "PUBLISHED") {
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
  if (!isMediaKind(rawKind)) return jsonError("Unsupported file type.", 404);
  const access = await getAuthorizedListing(id);
  if ("response" in access) return access.response;

  const contentLength = Number(request.headers.get("content-length"));
  const maximumRequestBytes = (rawKind === "image" ? MAX_IMAGE_BYTES : MAX_DOCUMENT_BYTES) + 256 * 1024;
  if (Number.isFinite(contentLength) && contentLength > maximumRequestBytes) return jsonError("This upload is larger than the allowed file size.", 413);

  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return jsonError("Choose a valid file and try again.", 400);
  }

  const file = form.get("file");
  if (!(file instanceof File) || file.size === 0) return jsonError("Choose a file to upload.", 400);

  if (rawKind === "image" && file.size > MAX_IMAGE_BYTES) return jsonError("Images must be 8 MB or smaller.", 400);
  if (rawKind === "document" && file.size > MAX_DOCUMENT_BYTES) return jsonError("PDFs must be 15 MB or smaller.", 400);
  const bytes = new Uint8Array(await file.arrayBuffer());
  let contentType = "";
  let extension = "";
  if (rawKind === "image") {
    const png = bytes.length >= 8 && bytes.slice(0, 8).join(",") === "137,80,78,71,13,10,26,10";
    const jpeg = bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
    const webp = bytes.length >= 12 && new TextDecoder().decode(bytes.slice(0, 4)) === "RIFF" && new TextDecoder().decode(bytes.slice(8, 12)) === "WEBP";
    if (jpeg) { contentType = "image/jpeg"; extension = "jpg"; }
    else if (png) { contentType = "image/png"; extension = "png"; }
    else if (webp) { contentType = "image/webp"; extension = "webp"; }
    else return jsonError("Use a JPEG, PNG, or WebP image.", 400);
  } else {
    if (new TextDecoder().decode(bytes.slice(0, 5)) !== "%PDF-") return jsonError("Only valid PDF files can be uploaded here.", 400);
    contentType = "application/pdf";
    extension = "pdf";
  }

  const bucket = rawKind === "image" ? IMAGE_BUCKET : DOCUMENT_BUCKET;
  const storagePath = `${access.agentId}/${access.property.id}/${randomUUID()}.${extension}`;
  const { error: uploadError } = await access.supabase.storage.from(bucket).upload(storagePath, bytes, {
    contentType,
    upsert: false,
  });
  if (uploadError) return jsonError("The file could not be stored. Please try again.", 502);

  if (rawKind === "image") {
    const altText = typeof form.get("alt_text") === "string" ? String(form.get("alt_text")).trim().slice(0, 250) : "";
    const { data, error } = await access.supabase
      .from("property_images")
      .insert({ property_id: access.property.id, storage_path: storagePath, alt_text: altText || null })
      .select("id, alt_text, display_order, created_at")
      .single();
    if (error || !data) {
      const { error: cleanupError } = await access.supabase.storage.from(bucket).remove([storagePath]);
      if (cleanupError) console.error("Property image cleanup failed after metadata insert error.", cleanupError.message);
      return jsonError("The image record could not be saved. Please try again.", 502);
    }
    const { data: signed, error: signError } = await access.supabase.storage.from(bucket).createSignedUrl(storagePath, 300);
    if (signError || !signed) return jsonError("The image was saved, but its preview is not available yet. Refresh the page.", 502);
    return NextResponse.json({ media: { id: data.id, altText: data.alt_text, displayOrder: data.display_order, createdAt: data.created_at, url: signed.signedUrl } }, { status: 201 });
  }

  const documentType = typeof form.get("document_type") === "string" ? String(form.get("document_type")).trim().slice(0, 100) : "";
  const documentName = safeFileName(file.name);
  const visibility = form.get("visibility") === "PUBLIC" ? "PUBLIC" : "PRIVATE";
  if (!documentType) {
    await access.supabase.storage.from(bucket).remove([storagePath]);
    return jsonError("Choose a document category.", 400);
  }
  const { data, error } = await access.supabase
    .from("property_documents")
    .insert({ property_id: access.property.id, storage_path: storagePath, document_type: documentType, document_name: documentName, visibility })
    .select("id, document_type, document_name, visibility, created_at")
    .single();
  if (error || !data) {
    const { error: cleanupError } = await access.supabase.storage.from(bucket).remove([storagePath]);
    if (cleanupError) console.error("Property document cleanup failed after metadata insert error.", cleanupError.message);
    return jsonError("The document record could not be saved. Please try again.", 502);
  }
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
  try { payload = await request.json(); } catch { return jsonError("The file could not be identified.", 400); }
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

  const { error: deleteRowError } = rawKind === "image"
    ? await access.supabase.from("property_images").delete().eq("id", media.id).eq("property_id", access.property.id)
    : await access.supabase.from("property_documents").delete().eq("id", media.id).eq("property_id", access.property.id);
  if (deleteRowError) return jsonError("The file record could not be removed.", 500);
  const { error: deleteObjectError } = await access.supabase.storage.from(bucket).remove([media.storage_path]);
  if (deleteObjectError) {
    const metadata = rawKind === "image"
      ? await access.supabase.from("property_images").insert({ id: media.id, property_id: access.property.id, storage_path: media.storage_path, alt_text: media.alt_text ?? null, display_order: media.display_order ?? 0, created_at: media.created_at })
      : await access.supabase.from("property_documents").insert({ id: media.id, property_id: access.property.id, storage_path: media.storage_path, document_type: media.document_type ?? "", document_name: media.document_name ?? "", visibility: media.visibility ?? "PRIVATE", created_at: media.created_at });
    if (metadata.error) console.error("Property media record restoration failed after storage deletion error.", metadata.error.message);
    return jsonError("The file could not be fully removed. Refresh before continuing.", 502);
  }
  return NextResponse.json({ success: true });
}
