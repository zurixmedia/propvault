import { createClient } from "@/lib/supabase/server";
import type { Property } from "@/lib/types/property";

/**
 * Explicit columns selected for property listings.
 * Avoids SELECT * while ensuring all fields required by the Property type are retrieved.
 */
export const PROPERTY_LISTING_COLUMNS =
  "id, agent_id, title, description, listing_type, property_type, price, rent_price, bedrooms, bathrooms, size_sqm, address, city, state, country, status, created_at, updated_at";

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
export async function getPublishedProperties(): Promise<Property[]> {
  const supabase = await createClient();

  const { data, error } = await supabase
    .from("properties")
    .select(PROPERTY_LISTING_COLUMNS)
    .eq("status", "PUBLISHED")
    .order("created_at", { ascending: false });

  if (error) {
    throw new Error(`Failed to fetch published properties: ${error.message}`);
  }

  return (data ?? []) as unknown as Property[];
}
