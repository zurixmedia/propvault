import type { createClient } from "@/lib/supabase/server";

type SupabaseServerClient = Awaited<ReturnType<typeof createClient>>;

/** The database function derives the role from private membership and auth.uid(). */
export async function isCurrentUserPropvaultAdmin(supabase: SupabaseServerClient): Promise<boolean> {
  const { data, error } = await supabase.rpc("is_current_user_propvault_admin");
  if (error) throw new Error(`Could not confirm administrator access: ${error.message}`);
  return data === true;
}
