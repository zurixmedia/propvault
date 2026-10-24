export type PropertyMediaBucket = "property-images" | "property-documents";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** Validates the canonical owner/property/object path used by Storage policies. */
export function isValidPropertyMediaPath(
  bucket: PropertyMediaBucket,
  path: string,
  agentId: string,
  propertyId: string,
): boolean {
  if (!UUID.test(agentId) || !UUID.test(propertyId)) return false;
  const segments = path.split("/");
  if (segments.length !== 3 || segments[0] !== agentId || segments[1] !== propertyId) return false;

  const file = segments[2];
  const dot = file.lastIndexOf(".");
  if (dot < 0 || !UUID.test(file.slice(0, dot))) return false;
  const extension = file.slice(dot + 1);
  return bucket === "property-images"
    ? ["jpg", "png", "webp"].includes(extension)
    : extension === "pdf";
}

export type ValidatedMediaType = { contentType: string; extension: string };

export const PROPERTY_MEDIA_LIMITS = {
  image: 8 * 1024 * 1024,
  document: 15 * 1024 * 1024,
} as const;

/** Sniffs the supported format signatures. This is not a full decoder/parser. */
export function detectMediaType(
  kind: "image" | "document",
  bytes: Uint8Array,
): ValidatedMediaType | null {
  if (kind === "document") {
    return new TextDecoder().decode(bytes.slice(0, 5)) === "%PDF-"
      ? { contentType: "application/pdf", extension: "pdf" }
      : null;
  }

  const png = bytes.length >= 8 && bytes.slice(0, 8).join(",") === "137,80,78,71,13,10,26,10";
  if (png) return { contentType: "image/png", extension: "png" };
  const jpeg = bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  if (jpeg) return { contentType: "image/jpeg", extension: "jpg" };
  const webp = bytes.length >= 12
    && new TextDecoder().decode(bytes.slice(0, 4)) === "RIFF"
    && new TextDecoder().decode(bytes.slice(8, 12)) === "WEBP";
  return webp ? { contentType: "image/webp", extension: "webp" } : null;
}

/** A non-empty browser MIME declaration must agree with the detected bytes. */
export function isDeclaredMediaTypeCompatible(
  declaredType: string,
  detected: ValidatedMediaType,
): boolean {
  return !declaredType.trim() || declaredType.trim().toLowerCase() === detected.contentType;
}

export function isWithinMediaLimit(kind: "image" | "document", size: number): boolean {
  return Number.isSafeInteger(size) && size > 0 && size <= PROPERTY_MEDIA_LIMITS[kind];
}
