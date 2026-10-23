import Link from "next/link";
import { redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import AccountProfileForm from "@/app/components/account/AccountProfileForm";
import { saveAccountProfileAction } from "./actions";
import { createClient } from "@/lib/supabase/server";

export default async function AccountProfilePage({ searchParams }: { searchParams: Promise<{ notice?: string }> }) {
  const { notice } = await searchParams;
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Faccount%2Fprofile");

  const { data: profile, error } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", user.id)
    .maybeSingle();
  if (error) throw new Error(`Could not load your account profile: ${error.message}`);

  return (
    <main className="min-h-[68vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <section className="mx-auto max-w-2xl rounded-2xl border border-[#e4dfd5] bg-white p-6 shadow-[0_12px_32px_rgba(11,31,38,0.05)] sm:p-10">
        <Link href="/account" className="inline-flex min-h-9 items-center text-sm font-semibold text-[#365c49] underline underline-offset-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">← Your account</Link>
        <p className="mt-7 text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Account details</p>
        <h1 className="mt-3 font-display text-3xl font-semibold tracking-tight text-[#172f35] sm:text-4xl">Your profile name</h1>
        <p className="mt-3 text-sm leading-6 text-[#58676a]">This name is used for your private account record. Your public agent display name is managed separately.</p>
        {notice === "profile-save-failed" && <p role="status" className="mt-5 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">Your email was confirmed, but your account name did not save automatically. Add it here to finish setting up your account.</p>}
        <AccountProfileForm action={saveAccountProfileAction} initialFullName={profile?.full_name ?? ""} />
      </section>
      <Footer />
    </main>
  );
}
