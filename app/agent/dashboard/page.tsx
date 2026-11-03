import Link from "next/link";
import { redirect } from "next/navigation";
import AgentShell from "@/app/components/agent/AgentShell";
import { getAgentApplicationDisplayStatus, getAgentDashboardAccess, getAgentDashboardListings } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";
import { authPathWithNext } from "@/lib/auth/redirects";
import type { AgentDashboardDisclosure, AgentDashboardProperty } from "@/lib/data/agent-dashboard";
import type { ListingType, PropertyStatus } from "@/lib/types/property";

function formatListingType(type: ListingType): string {
  switch (type) {
    case "SALE": return "For sale";
    case "RENT": return "For rent";
    case "BOTH": return "Sale or rent";
  }
}

function formatStatus(status: PropertyStatus): string {
  switch (status) {
    case "DRAFT": return "Draft";
    case "PUBLISHED": return "Published";
    case "ARCHIVED": return "Archived";
  }
}

function formatDisclosureStatus(status: AgentDashboardDisclosure["status"]): string {
  switch (status) {
    case "DRAFT": return "Disclosure · Draft";
    case "SUBMITTED": return "Disclosure · Submitted";
    case "VERIFIED": return "Disclosure · Verified";
    case "REJECTED": return "Disclosure · Rejected";
  }
}

function formatPrice(property: AgentDashboardProperty): string {
  const amount = (value: number) => new Intl.NumberFormat("en-NG", { maximumFractionDigits: 0 }).format(value);
  if (property.listing_type === "RENT") {
    return property.rent_price === null ? "Price not set" : `${amount(property.rent_price)} / month`;
  }
  if (property.listing_type === "SALE") {
    return property.price === null ? "Price not set" : amount(property.price);
  }
  const values = [
    property.price === null ? null : `${amount(property.price)} sale`,
    property.rent_price === null ? null : `${amount(property.rent_price)} / month rent`,
  ].filter((value): value is string => value !== null);
  return values.length ? values.join(" · ") : "Price not set";
}

function getLocation(property: AgentDashboardProperty): string {
  const values = [property.city, property.state, property.country].filter(Boolean);
  return values.length ? values.join(", ") : "Location not provided";
}

function StatusPill({ children, tone = "neutral" }: { children: React.ReactNode; tone?: "neutral" | "green" | "amber" | "red" }) {
  const toneClass = {
    neutral: "bg-[#eeece6] text-[#4f5e61]",
    green: "bg-[#e8eee8] text-[#476451]",
    amber: "bg-[#fff2c7] text-[#725810]",
    red: "bg-[#f7e9e5] text-[#914b3e]",
  }[tone];
  return <span className={`inline-flex w-fit items-center rounded-full px-3 py-1 text-xs font-semibold ${toneClass}`}>{children}</span>;
}

function listingTone(status: PropertyStatus): "neutral" | "green" | "amber" {
  if (status === "PUBLISHED") return "green";
  if (status === "DRAFT") return "amber";
  return "neutral";
}

function disclosureTone(status: AgentDashboardDisclosure["status"]): "neutral" | "green" | "amber" | "red" {
  if (status === "VERIFIED") return "green";
  if (status === "SUBMITTED") return "amber";
  if (status === "REJECTED") return "red";
  return "neutral";
}

export default async function AgentDashboardPage({ searchParams }: { searchParams: Promise<{ notice?: string | string[] }> }) {
  const { notice } = await searchParams;
  const supabase = await createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();

  // An auth provider error cannot be treated as a valid session. Send the
  // visitor through the existing sign-in flow instead of rendering a data
  // failure state for someone whose session could not be verified.
  if (authError || !user) redirect(authPathWithNext("/auth/login", "/agent/dashboard"));

  const access = await getAgentDashboardAccess(supabase, user.id);
  if (!access || access.latestVerificationStatus !== "VERIFIED") {
    const hasAgentProfile = access !== null;
    const verificationStatus = getAgentApplicationDisplayStatus(access);
    return (
      <main className="min-h-[65vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
        <div className="mx-auto max-w-3xl rounded-2xl border border-[#e4dfd5] bg-white px-6 py-12 text-center shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:px-12">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace</p>
          <h1 className="mt-2 font-display text-3xl font-semibold text-[#172f35]">Dashboard access unavailable</h1>
          <p className="mx-auto mt-3 max-w-xl text-sm leading-6 text-[#58676a]">
            {!hasAgentProfile
              ? "There is no agent profile linked to this account yet. Start onboarding to create one; profile creation does not grant verification or listing access."
              : verificationStatus === "PENDING"
                ? "Your application is awaiting administrator review. Listing tools remain unavailable until the status is approved."
                : verificationStatus === "CHANGES_REQUESTED"
                  ? access?.applicantFeedback || "An administrator requested changes to your verification application. Update it in onboarding."
                  : verificationStatus === "REJECTED"
                    ? access?.applicantFeedback || "Your application was rejected. Contact Propvault support for next steps."
                    : "An agent profile exists, but no verification application is on record. Submit one from onboarding. Listing tools remain unavailable until approval is recorded."}
          </p>
          <div className="mt-7 flex flex-wrap justify-center gap-3">
            {!hasAgentProfile && <Link href="/agent/onboarding" className="inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Start onboarding</Link>}
            {hasAgentProfile && <Link href="/agent/onboarding" className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4ca] px-5 text-sm font-semibold text-[#365c49] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">View onboarding status</Link>}
            <Link href="/account" className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4ca] px-5 text-sm font-semibold text-[#263c42] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Your account</Link>
          </div>
        </div>
      </main>
    );
  }

  const { properties, disclosures } = await getAgentDashboardListings(supabase, access.agent.id);
  const disclosuresByProperty = new Map(disclosures.map((disclosure) => [disclosure.property_id, disclosure]));
  const publishedCount = properties.filter((property) => property.status === "PUBLISHED").length;
  const draftCount = properties.filter((property) => property.status === "DRAFT").length;
  const submittedCount = disclosures.filter((disclosure) => disclosure.status === "SUBMITTED").length;
  const agentName = access.agent.display_name?.trim();
  const verificationStatus = getAgentApplicationDisplayStatus(access);
  const isPending = verificationStatus === "PENDING";

  return (
    <AgentShell activePath="/agent/dashboard">
      <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
        <div className="mx-auto max-w-6xl px-5 pb-16 pt-8 sm:px-8 sm:pb-20 sm:pt-10 lg:px-10">
          {/* White header row */}
          <div className="flex flex-wrap items-end justify-between gap-4 rounded-2xl border border-[#e4dfd5] bg-white px-6 py-6 shadow-[0_4px_16px_rgba(11,31,38,0.04)] sm:px-8 sm:py-7">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace</p>
              <h1 className="mt-2 font-display text-3xl font-semibold text-[#172f35] sm:text-4xl">
                Welcome back{agentName ? `, ${agentName}` : ""}!
              </h1>
              <p className="mt-2 text-sm leading-6 text-[#58676a]">A clear view of the listings connected to your approved agent profile.</p>
            </div>
            <div className="flex flex-wrap gap-2">
              <Link href="/agent/listings/new" className="inline-flex min-h-10 items-center rounded-lg bg-[#1a3d2b] px-4 text-sm font-semibold text-white transition-colors hover:bg-[#153324] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Add property</Link>
              <Link href="/properties" className="inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-4 text-sm font-semibold text-[#263c42] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
            </div>
          </div>

          {/* Pending review banner */}
          {isPending && (
            <div className="mt-5 flex items-start gap-3 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-4">
              <svg className="mt-0.5 h-5 w-5 shrink-0 text-[#c58a24]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 9v4m0 4h.01M10.29 3.86L1.82 18a2 2 0 001.71 3h16.94a2 2 0 001.71-3L13.71 3.86a2 2 0 00-3.42 0z" />
              </svg>
              <p className="text-sm leading-6 text-[#665528]">
                <strong className="font-semibold">Your agent application is under review.</strong> Listing tools remain unavailable until an administrator approves your profile.
              </p>
            </div>
          )}

          {notice === "created" && <p role="status" className="mt-5 rounded-xl border border-[#c9d8c9] bg-[#edf4ec] px-4 py-3 text-sm font-medium text-[#365c49]">Draft saved. You can continue editing it from your listings.</p>}
          {notice === "updated" && <p role="status" className="mt-5 rounded-xl border border-[#c9d8c9] bg-[#edf4ec] px-4 py-3 text-sm font-medium text-[#365c49]">Your listing changes have been saved.</p>}
          {notice === "published-read-only" && <p role="status" className="mt-5 rounded-xl border border-[#eadfbf] bg-[#fff8e6] px-4 py-3 text-sm leading-6 text-[#665528]">This published listing can be edited only after its disclosure is verified.</p>}

          {/* Summary cards */}
          <section id="summary" aria-labelledby="summary-heading" className="mt-7 scroll-mt-24">
            <dl className="grid grid-cols-2 gap-4 lg:grid-cols-4">
              {/* Listings card */}
              <div className="rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_4px_16px_rgba(11,31,38,0.04)]">
                <div className="flex items-center gap-2 text-[#748084]">
                  <span aria-hidden="true" className="text-lg">🏠</span>
                  <dt className="text-xs font-semibold uppercase tracking-[0.1em]">Listings</dt>
                </div>
                <dd className="mt-3 font-display text-4xl font-medium tracking-tight text-[#172f35]">{properties.length}</dd>
              </div>

              {/* Verification card */}
              <div className={`rounded-2xl border p-5 shadow-[0_4px_16px_rgba(11,31,38,0.04)] ${isPending ? "border-[#eadfbf] bg-[#fff2c7]" : "border-[#e4dfd5] bg-white"}`}>
                <div className={`flex items-center gap-2 ${isPending ? "text-[#725810]" : "text-[#748084]"}`}>
                  <span aria-hidden="true" className="text-lg">✅</span>
                  <dt className="text-xs font-semibold uppercase tracking-[0.1em]">Verification</dt>
                </div>
                <dd className={`mt-3 font-display text-2xl font-semibold tracking-tight ${isPending ? "text-[#725810]" : "text-[#172f35]"}`}>
                  {isPending ? "Pending" : "Verified"}
                </dd>
              </div>

              {/* Messages card */}
              <div className="rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_4px_16px_rgba(11,31,38,0.04)]">
                <div className="flex items-center gap-2 text-[#748084]">
                  <span aria-hidden="true" className="text-lg">💬</span>
                  <dt className="text-xs font-semibold uppercase tracking-[0.1em]">Messages</dt>
                </div>
                <dd className="mt-3 font-display text-4xl font-medium tracking-tight text-[#172f35]">2</dd>
              </div>

              {/* Account Type card */}
              <div className="rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_4px_16px_rgba(11,31,38,0.04)]">
                <div className="flex items-center gap-2 text-[#748084]">
                  <span aria-hidden="true" className="text-lg">🏷️</span>
                  <dt className="text-xs font-semibold uppercase tracking-[0.1em]">Account Type</dt>
                </div>
                <dd className="mt-3 font-display text-2xl font-semibold tracking-tight text-[#172f35]">Agent</dd>
              </div>
            </dl>
          </section>

          {/* Listings section */}
          <section id="listings" aria-labelledby="listings-heading" className="mt-9 scroll-mt-24 sm:mt-12">
            <div className="flex flex-wrap items-end justify-between gap-3 border-b border-[#e7e2d8] pb-4">
              <div>
                <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">Your portfolio</p>
                <h2 id="listings-heading" className="mt-2 font-display text-2xl font-semibold text-[#172f35] sm:text-3xl">My listings</h2>
              </div>
              <p className="text-sm text-[#69777a]">{properties.length} {properties.length === 1 ? "listing" : "listings"}</p>
            </div>

            {properties.length > 0 ? (
              <>
                <div className="mt-4 hidden grid-cols-[minmax(0,1.5fr)_minmax(10rem,0.75fr)_minmax(8rem,0.65fr)_minmax(9rem,0.7fr)_auto] gap-5 px-5 pb-2 text-[0.68rem] font-semibold uppercase tracking-[0.14em] text-[#778487] lg:grid">
                  <span>Property</span><span>Asking price</span><span>Listing</span><span>Disclosure</span><span>Open</span>
                </div>
                <ul className="overflow-hidden rounded-2xl border border-[#e4dfd5] bg-white">
                  {properties.map((property) => {
                    const disclosure = disclosuresByProperty.get(property.id);
                    return (
                      <li key={property.id} className="border-b border-[#ece8df] p-4 last:border-b-0 sm:p-5">
                        <div className="grid gap-4 lg:grid-cols-[minmax(0,1.5fr)_minmax(10rem,0.75fr)_minmax(8rem,0.65fr)_minmax(9rem,0.7fr)_auto] lg:items-center lg:gap-5">
                          <div className="min-w-0">
                            <p className="text-[0.68rem] font-semibold uppercase tracking-[0.13em] text-[#748084]">{property.property_type} <span className="px-1 text-[#b4aa92]">/</span> {formatListingType(property.listing_type)}</p>
                            <h3 className="mt-2 break-words font-display text-xl font-semibold leading-snug text-[#203c32]">{property.title}</h3>
                            <p className="mt-1 text-sm text-[#58676a]">{getLocation(property)}</p>
                          </div>

                          <div>
                            <p className="text-sm font-semibold text-[#263c42]">{formatPrice(property)}</p>
                            {(property.price !== null || property.rent_price !== null) && <p className="mt-1 text-xs text-[#748084]">Currency not specified</p>}
                          </div>

                          <div className="flex flex-wrap items-center gap-2 lg:hidden">
                            <StatusPill tone={listingTone(property.status)}>{formatStatus(property.status)}</StatusPill>
                            {disclosure ? <StatusPill tone={disclosureTone(disclosure.status)}>{formatDisclosureStatus(disclosure.status)}</StatusPill> : <StatusPill>No disclosure record</StatusPill>}
                          </div>
                          <div className="hidden lg:block"><StatusPill tone={listingTone(property.status)}>{formatStatus(property.status)}</StatusPill></div>
                          <div className="hidden lg:block">{disclosure ? <StatusPill tone={disclosureTone(disclosure.status)}>{formatDisclosureStatus(disclosure.status)}</StatusPill> : <StatusPill>No disclosure record</StatusPill>}</div>

                          <div className="flex flex-wrap gap-2">
                            {property.status === "PUBLISHED" && <Link href={`/properties/${property.id}`} className="inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-3 text-sm font-semibold text-[#365c49] transition-colors hover:bg-[#f4f6f1] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">View<span aria-hidden="true" className="ml-2">↗</span></Link>}
                            {(property.status !== "PUBLISHED" || disclosure?.status === "VERIFIED") && <Link href={`/agent/listings/${property.id}/edit`} className="inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] px-3 text-sm font-semibold text-[#263c42] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Edit</Link>}
                          </div>
                        </div>
                      </li>
                    );
                  })}
                </ul>
              </>
            ) : (
              <div className="mt-5 rounded-2xl border border-dashed border-[#d6d0c4] bg-white/75 px-6 py-10 text-center sm:px-10 sm:py-12">
                <h3 className="font-display text-2xl font-semibold text-[#203c32]">No listings linked to this profile</h3>
                <p className="mx-auto mt-3 max-w-xl text-sm leading-6 text-[#58676a]">Start with a draft. It stays private while you add confirmed details, and you can return to edit it whenever you need.</p>
                <Link href="/agent/listings/new" className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#1a3d2b] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#153324] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Add your first property</Link>
              </div>
            )}
          </section>

          {properties.length > 0 && <p className="mt-6 rounded-xl border border-[#eadfbf] bg-[#fff8e6] p-4 text-xs leading-5 text-[#665528]">You can create and edit draft listings here. Submission for review, publishing, unpublishing, and image uploads are not available yet.</p>}

          {/* Stats summary (disclosures submitted) */}
          {submittedCount > 0 && publishedCount > 0 && draftCount >= 0 && <span className="sr-only">{submittedCount} disclosures submitted, {publishedCount} published, {draftCount} drafts</span>}
        </div>
      </main>
    </AgentShell>
  );
}
