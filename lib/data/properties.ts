import { createClient } from "@/lib/supabase/server";
import type { Property } from "@/lib/types/property";

/**
 * Standard UUID regex for validating property identifiers before querying.
 */
export const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Validates whether a string matches the UUID format.
 * Prevents unnecessary database queries on malformed parameters.
 */
export function isValidUuid(id: string): boolean {
  return UUID_REGEX.test(id);
}

/**
 * Explicit columns selected for property queries.
 * Avoids SELECT * while ensuring all fields required by the Property type are retrieved.
 */
export const PROPERTY_LISTING_COLUMNS =
  "id, agent_id, title, description, listing_type, property_type, price, rent_price, bedrooms, bathrooms, size_sqm, address, city, state, country, status, created_at, updated_at";

export type PropertyDiscoveryFilters = {
  city?: string;
  listingType?: "SALE" | "RENT";
  limit?: number;
};

export type PropertyWithPrimaryImage = Property & {
  primaryImage: { url: string; altText: string | null } | null;
};

/**
 * Retrieves published properties from the database.
 *
 * Uses the Supabase server client (inheriting cookie context and RLS policies),
 * explicitly filters by status = 'PUBLISHED', orders results newest-first,
 * and throws on database error so failures are not silently swallowed.
 *
 * @returns Promise resolving to an array of published Property objects (empty array if no published properties exist).
 * @throws Error if the database query fails.
 */
export async function getPublishedProperties(
  filters: PropertyDiscoveryFilters = {},
): Promise<PropertyWithPrimaryImage[]> {
  const supabase = await createClient();

  let query = supabase
    .from("properties")
    .select(PROPERTY_LISTING_COLUMNS)
    .eq("status", "PUBLISHED")
    .order("created_at", { ascending: false });

  const city = filters.city?.trim();
  if (city) {
    query = query.ilike("city", `%${city}%`);
  }

  if (filters.listingType === "SALE") {
    query = query.in("listing_type", ["SALE", "BOTH"]);
  } else if (filters.listingType === "RENT") {
    query = query.in("listing_type", ["RENT", "BOTH"]);
  }

  if (filters.limit !== undefined) {
    query = query.limit(filters.limit);
  }

  const { data, error } = await query;

  if (error) {
    throw new Error(`Failed to fetch published properties: ${error.message}`);
  }

  const properties = (data ?? []) as unknown as Property[];
  if (properties.length === 0) return [];

  const { data: images, error: imagesError } = await supabase
    .from("property_images")
    .select("property_id, storage_path, alt_text, display_order")
    .in("property_id", properties.map((property) => property.id))
    .order("display_order", { ascending: true });
  if (imagesError) throw new Error(`Failed to fetch published property images: ${imagesError.message}`);

  const paths = (images ?? []).map((image) => image.storage_path);
  const { data: signedImages, error: signingError } = paths.length
    ? await supabase.storage.from("property-images").createSignedUrls(paths, 300)
    : { data: [], error: null };
  if (signingError) throw new Error(`Failed to prepare published property images: ${signingError.message}`);

  const signedByPath = new Map(paths.map((path, index) => [path, signedImages?.[index]?.signedUrl ?? null]));
  const imageByProperty = new Map<string, { url: string; altText: string | null }>();
  for (const image of images ?? []) {
    const url = signedByPath.get(image.storage_path);
    if (url && !imageByProperty.has(image.property_id)) imageByProperty.set(image.property_id, { url, altText: image.alt_text });
  }

  return properties.map((property) => ({ ...property, primaryImage: imageByProperty.get(property.id) ?? null }));
}

/**
 * Retrieves a single published property by its UUID.
 *
 * Uses the Supabase server client, filtering by ID and status = 'PUBLISHED'.
 * Returns the property if found, or null if no accessible published property matches.
 * Throws on database or network errors to distinguish missing records from query failures.
 *
 * @param id The UUID of the property to retrieve.
 * @returns Promise resolving to the Property if found, or null if not found.
 * @throws Error if the database query fails.
 */
export async function getPublishedPropertyById(
  id: string,
): Promise<Property | null> {
  const supabase = await createClient();

  const { data, error } = await supabase
    .from("properties")
    .select(PROPERTY_LISTING_COLUMNS)
    .eq("id", id)
    .eq("status", "PUBLISHED")
    .maybeSingle();

  if (error) {
    throw new Error(`Failed to fetch published property: ${error.message}`);
  }

  return (data as unknown as Property) ?? null;
}
