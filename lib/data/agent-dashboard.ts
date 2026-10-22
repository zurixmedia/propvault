import type { ListingType, PropertyStatus } from "@/lib/types/property";

export type DashboardAgent = {
  id: string;
  display_name: string | null;
};

export type AgentDashboardAccess = {
  agent: DashboardAgent;
  latestVerificationStatus: "PENDING" | "VERIFIED" | "REJECTED" | null;
};

export type AgentDashboardProperty = {
  id: string;
  title: string;
  listing_type: ListingType;
  property_type: string;
  price: number | null;
  rent_price: number | null;
  city: string | null;
  state: string | null;
  country: string | null;
  status: PropertyStatus;
  created_at: string;
  updated_at: string;
};

export type AgentDashboardDisclosure = {
  property_id: string;
  status: "DRAFT" | "SUBMITTED" | "VERIFIED" | "REJECTED";
  updated_at: string;
};

type SupabaseServerClient = Awaited<ReturnType<typeof import("@/lib/supabase/server").createClient>>;

/**
 * The caller supplies a user ID obtained from auth.getUser(). Both queries use
 * the signed-in server client and rely on the corresponding owner-only RLS
 * policies. The latest verification status matches private.is_verified_agent.
 */
export async function getAgentDashboardAccess(
  supabase: SupabaseServerClient,
  userId: string,
): Promise<AgentDashboardAccess | null> {
  const { data: agentRow, error: agentError } = await supabase
    .from("agent_profiles")
    .select("id, display_name")
    .eq("profile_id", userId)
    .maybeSingle();

  if (agentError) {
    throw new Error(`Failed to load the signed-in agent profile: ${agentError.message}`);
  }
  if (!agentRow) return null;

  const { data: verificationRow, error: verificationError } = await supabase
    .from("agent_verifications")
    .select("status")
    .eq("agent_id", agentRow.id)
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();

  if (verificationError) {
    throw new Error(`Failed to load agent authorization status: ${verificationError.message}`);
  }

  return {
    agent: agentRow as DashboardAgent,
    latestVerificationStatus: (verificationRow?.status as AgentDashboardAccess["latestVerificationStatus"]) ?? null,
  };
}

export async function getAgentDashboardListings(
  supabase: SupabaseServerClient,
  agentId: string,
): Promise<{ properties: AgentDashboardProperty[]; disclosures: AgentDashboardDisclosure[] }> {
  const { data: propertyRows, error: propertiesError } = await supabase
    .from("properties")
    .select("id, title, listing_type, property_type, price, rent_price, city, state, country, status, created_at, updated_at")
    .eq("agent_id", agentId)
    .order("updated_at", { ascending: false });

  if (propertiesError) {
    throw new Error(`Failed to load agent listings: ${propertiesError.message}`);
  }

  const properties = (propertyRows ?? []) as unknown as AgentDashboardProperty[];
  if (properties.length === 0) return { properties, disclosures: [] };

  const { data: disclosureRows, error: disclosuresError } = await supabase
    .from("property_disclosures")
    .select("property_id, status, updated_at")
    .in("property_id", properties.map((property) => property.id));

  if (disclosuresError) {
    throw new Error(`Failed to load listing review statuses: ${disclosuresError.message}`);
  }

  return {
    properties,
    disclosures: (disclosureRows ?? []) as unknown as AgentDashboardDisclosure[],
  };
}
