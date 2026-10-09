import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export default async function AccountPage() {
  const supabase = await createClient();

  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    redirect("/auth/login");
  }

  const { data: profile, error } = await supabase
    .from("profiles")
    .select("id, full_name, phone, avatar_url")
    .eq("id", user.id)
    .single();

  if (error) {
    throw new Error(`Failed to load profile: ${error.message}`);
  }

  return (
    <main className="mx-auto max-w-3xl px-6 py-20">
      <h1 className="font-display text-4xl">Your Account</h1>

      <div className="mt-8 space-y-4 rounded-lg border border-white/10 p-6">
        <div>
          <p className="text-sm opacity-60">Email</p>
          <p>{user.email}</p>
        </div>

        <div>
          <p className="text-sm opacity-60">User ID</p>
          <p className="break-all font-data text-sm">{user.id}</p>
        </div>

        <div>
          <p className="text-sm opacity-60">Name</p>
          <p>{profile.full_name || "Not set"}</p>
        </div>
      </div>
    </main>
  );
}
<form action="/auth/logout" method="post" className="mt-8">
  <button type="submit" className="rounded-md border border-white/20 px-4 py-2">
    Sign out
  </button>
</form>;
