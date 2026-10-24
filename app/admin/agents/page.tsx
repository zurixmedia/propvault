import Link from "next/link";
import { redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import { isCurrentUserPropvaultAdmin } from "@/lib/data/admin";
import { createClient } from "@/lib/supabase/server";

type PendingApplication = {
  application_id: string;
  full_name: string;
  agency_name: string | null;
  jurisdiction: string;
  submitted_at: string;
};

export default async function AdminAgentApplicationsPage() {
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) redirect("/auth/login?next=%2Fadmin%2Fagents");

  let isAdmin = false;
  try {
    isAdmin = await isCurrentUserPropvaultAdmin(supabase);
  } catch {
    return <AdminAccessMessage message="Administrator access could not be checked. Try again later." />;
  }
  if (!isAdmin) return <AdminAccessMessage message="This page is available to authorized Propvault reviewers only." />;

  const { data, error } = await supabase.rpc("admin_list_pending_agent_applications");
  if (error) return <AdminAccessMessage message="Pending applications could not be loaded. No review decision was changed." />;
  const applications = (data ?? []) as PendingApplication[];

  return (
    <main className="min-h-[70vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <section className="mx-auto max-w-5xl">
        <Link href="/account" className="text-sm font-semibold text-[#365c49] underline underline-offset-4">← Your account</Link>
        <p className="mt-7 text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Propvault review workspace</p>
        <h1 className="mt-3 font-display text-4xl font-semibold tracking-tight text-[#172f35]">Agent applications</h1>
        <p className="mt-3 max-w-2xl text-sm leading-6 text-[#58676a]">Review each application before deciding. Approval verifies agent access only; property publication remains a separate review.</p>
        {applications.length ? (
          <ul className="mt-7 divide-y divide-[#e7e2d8] overflow-hidden rounded-2xl border border-[#e4dfd5] bg-white">
            {applications.map((application) => (
              <li key={application.application_id} className="flex flex-col gap-4 p-5 sm:flex-row sm:items-center sm:justify-between sm:p-6">
                <div>
                  <h2 className="font-display text-xl font-semibold text-[#203c32]">{application.full_name}</h2>
                  <p className="mt-1 text-sm text-[#58676a]">{application.agency_name || "Independent agent"} · {application.jurisdiction}</p>
                  <p className="mt-2 text-xs text-[#748084]">Submitted {new Date(application.submitted_at).toLocaleDateString("en")}</p>
                </div>
                <Link href={`/admin/agents/${application.application_id}`} className="inline-flex min-h-11 items-center justify-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white">Review application</Link>
              </li>
            ))}
          </ul>
        ) : (
          <p className="mt-7 rounded-2xl border border-[#e4dfd5] bg-white p-7 text-sm text-[#58676a]">There are no applications awaiting review.</p>
        )}
      </section>
      <Footer />
    </main>
  );
}

function AdminAccessMessage({ message }: { message: string }) {
  return (
    <main className="min-h-[70vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div className="mx-auto max-w-2xl rounded-2xl border border-[#e4dfd5] bg-white p-8 text-center">
        <h1 className="font-display text-2xl font-semibold text-[#172f35]">Agent review workspace</h1>
        <p role="status" className="mt-3 text-sm leading-6 text-[#58676a]">{message}</p>
        <Link href="/account" className="mt-5 inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-4 text-sm font-semibold text-[#365c49]">Return to account</Link>
      </div>
      <Footer />
    </main>
  );
}
