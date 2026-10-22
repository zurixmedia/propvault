import { createClient as createSupabaseClient } from "@supabase/supabase-js";
import type { PublicAgentProfile } from "@/lib/types/agent";

type AgentProfileRow = {
  id: string;
  display_name: string | null;
  avatar_url: string | null;
};

/**
 * Load the public directory with an anonymous client so authenticated users'
 * owner-only RLS policy cannot make an unverified profile appear in public.
 * The RLS policy admits only profiles whose latest verification is approved.
 */
export async function getPublicAgentProfiles(): Promise<PublicAgentProfile[]> {
  const supabase = createSupabaseClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    },
  );

  const { data, error } = await supabase
    .from("agent_profiles")
    .select("id, display_name, avatar_url")
    .not("display_name", "is", null)
    .order("display_name", { ascending: true });

  if (error) {
    throw new Error(`Failed to fetch public agent profiles: ${error.message}`);
  }

  return ((data ?? []) as unknown as AgentProfileRow[])
    .filter(
      (agent): agent is AgentProfileRow & { display_name: string } =>
        typeof agent.display_name === "string" &&
        agent.display_name.trim().length > 0,
    )
    .map((agent) => ({
      id: agent.id,
      display_name: agent.display_name.trim(),
      avatar_url: agent.avatar_url,
    }));
}
