"use server";

import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export type AccountProfileState = { error?: string };

export async function saveAccountProfileAction(
  _previousState: AccountProfileState,
  formData: FormData,
): Promise<AccountProfileState> {
  const fullName = String(formData.get("full_name") ?? "").trim();
  if (fullName.length < 2 || fullName.length > 120) {
    return { error: "Enter your name using 2 to 120 characters." };
  }

  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Faccount%2Fprofile");

  // The row is usually created by the auth trigger. Upsert also repairs a
  // missing row while RLS limits the id to the current authenticated user.
  const { error } = await supabase
    .from("profiles")
    .upsert({ id: user.id, full_name: fullName }, { onConflict: "id" });
  if (error) return { error: "We couldn't save your name. Please try again." };

  redirect("/account?profile=saved");
}
