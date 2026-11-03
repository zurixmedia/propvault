import Link from "next/link";
import Image from "next/image";
import { notFound } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import { getPropertyPublicDetails } from "@/lib/data/property-public-details";
import { getPublishedPropertyById, isValidUuid } from "@/lib/data/properties";
import type { Property, ListingType } from "@/lib/types/property";

const sectionLinkClass =
  "inline-flex min-h-10 items-center rounded-full border border-[#ddd8ce] bg-white px-4 text-sm font-medium text-[#263c42] transition-colors hover:border-[#b99a4a] hover:bg-[#faf7ef] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]";
const cardClass =
  "rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:p-8";

function formatListingType(type: ListingType): string {
  switch (type) {
    case "SALE":
      return "For sale";
    case "RENT":
      return "For rent";
    case "BOTH":
      return "Sale and rent";
  }
}

function formatAmount(amount: number): string {
  return new Intl.NumberFormat("en-NG", { maximumFractionDigits: 0 }).format(amount);
}

function formatPrice(property: Property): string {
  if (property.listing_type === "RENT") {
    return property.rent_price !== null ? `${formatAmount(property.rent_price)} / month` : "Price on inquiry";
  }
  if (property.listing_type === "SALE") {
    return property.price !== null ? formatAmount(property.price) : "Price on inquiry";
  }
  if (property.price !== null && property.rent_price !== null) {
    return `${formatAmount(property.price)} sale · ${formatAmount(property.rent_price)} / month rent`;
  }
  if (property.price !== null) return formatAmount(property.price);
  if (property.rent_price !== null) return `${formatAmount(property.rent_price)} / month`;
  return "Price on inquiry";
}

function formatDate(value: string | null): string | null {
  if (!value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime())
    ? null
    : date.toLocaleDateString("en", { year: "numeric", month: "long", day: "numeric" });
}

function formatLocation(property: Property): string | null {
  const parts = [property.address, property.city, property.state, property.country].filter(Boolean);
  return parts.length ? parts.join(", ") : null;
}

function EmptyState({ children }: { children: React.ReactNode }) {
  return (
    <p className="mt-5 rounded-xl border border-dashed border-[#d6d0c4] bg-[#faf9f5] px-5 py-6 text-sm leading-6 text-[#58676a]">
      {children}
    </p>
  );
}

function SectionTitle({ id, eyebrow, children }: { id: string; eyebrow: string; children: React.ReactNode }) {
  return (
    <div>
      <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">{eyebrow}</p>
      <h2 id={id} className="mt-2 font-display text-2xl font-semibold text-[#172f35] sm:text-3xl">{children}</h2>
    </div>
  );
}

function displayBoolean(value: boolean | null): string | null {
  if (value === null) return null;
  return value ? "Yes" : "No";
}

export default async function PropertyDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;

  if (!isValidUuid(id)) notFound();

  const property = await getPublishedPropertyById(id);
  if (!property) notFound();

  const details = await getPropertyPublicDetails(property.id, property.agent_id, property.listing_type);
  const location = formatLocation(property);
  const listedDate = formatDate(property.created_at);
  const overviewItems = [
    property.property_type ? ["Property type", property.property_type] : null,
    property.bedrooms !== null ? ["Bedrooms", String(property.bedrooms)] : null,
    property.bathrooms !== null ? ["Bathrooms", String(property.bathrooms)] : null,
    property.size_sqm !== null ? ["Floor area", `${Number(property.size_sqm).toLocaleString()} m²`] : null,
    property.address ? ["Street address", property.address] : null,
    property.city || property.state ? ["City / state", [property.city, property.state].filter(Boolean).join(", ")] : null,
    property.country ? ["Country", property.country] : null,
    listedDate ? ["Date listed", listedDate] : null,
  ].filter((item): item is [string, string] => item !== null);

  const sections = [
    ["overview", "Overview"],
    ["reports", "Structural reports"],
    ["disclosures", "Disclosures"],
    ["history", "Builder and history"],
    ["agent", "Agent"],
    ["documents", "Documents"],
    ...(property.listing_type === "RENT" || property.listing_type === "BOTH" ? [["rental", "Rental details"]] : []),
  ];

  const heroImage = details.images[0] ?? null;
  const thumbnailImages = details.images.slice(1);

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      {/* Hero image */}
      {heroImage && (
        <div className="w-full">
          <div className="relative aspect-[16/7] w-full overflow-hidden bg-[#ece9e1]">
            <Image
              src={heroImage.url}
              alt={heroImage.alt_text || `${property.title} hero photograph`}
              fill
              unoptimized
              priority
              sizes="100vw"
              className="object-cover"
            />
          </div>
          {thumbnailImages.length > 0 && (
            <div className="flex gap-2 overflow-x-auto bg-[#f0ede6] px-4 py-2 sm:px-6 lg:px-8">
              {thumbnailImages.map((image, index) => (
                <div key={image.id} className="relative h-20 w-28 shrink-0 overflow-hidden rounded-lg bg-[#ece9e1]">
                  <Image
                    src={image.url}
                    alt={image.alt_text || `${property.title} photograph ${index + 2}`}
                    fill
                    unoptimized
                    sizes="112px"
                    className="object-cover"
                  />
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      <div className="mx-auto max-w-7xl px-5 pb-16 pt-8 sm:px-8 sm:pb-20 sm:pt-12 lg:px-10">
        <Link href="/properties" className="inline-flex min-h-10 items-center gap-2 text-sm font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">
          <span aria-hidden="true">←</span> Back to properties
        </Link>

        <header id="overview" className="mt-7 scroll-mt-24 border-b border-[#e7e2d8] pb-8 sm:mt-9 sm:pb-10">
          <div className="flex flex-wrap items-center gap-2.5">
            {property.property_type && <span className="rounded-full bg-[#e8eee8] px-3 py-1 text-xs font-semibold text-[#476451]">{property.property_type}</span>}
            <span className="rounded-full bg-[#fff2c7] px-3 py-1 text-xs font-semibold text-[#725810]">{formatListingType(property.listing_type)}</span>
          </div>
          <h1 className="mt-4 max-w-4xl font-display text-4xl font-semibold leading-tight tracking-tight text-[#172f35] sm:text-5xl lg:text-6xl">{property.title}</h1>
          {location && <p className="mt-4 flex items-start gap-2 text-sm leading-6 text-[#58676a] sm:text-base"><svg className="mt-0.5 h-5 w-5 shrink-0 text-[#8b7742]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.7} d="M17.657 16.657 13.414 20.9a2 2 0 0 1-2.828 0l-4.243-4.243a8 8 0 1 1 11.314 0Z"/><path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.7} d="M15 11a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z"/></svg>{location}</p>}

          <div className="mt-7 grid gap-4 lg:grid-cols-[minmax(0,1fr)_auto] lg:items-end">
            <div className="rounded-2xl border border-[#e4dfd5] bg-white px-5 py-5 shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:px-7">
              <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">Asking price</p>
              <p className="mt-2 font-display text-3xl font-semibold leading-tight text-[#172f35] sm:text-4xl">{formatPrice(property)}</p>
              {(property.price !== null || property.rent_price !== null) && <p className="mt-2 text-xs text-[#69777a]">Currency is not specified in the listing data.</p>}
            </div>
            <div className="flex flex-wrap gap-3">
              {property.bedrooms !== null && <div className="min-w-24 rounded-xl border border-[#e4dfd5] bg-white px-4 py-3"><p className="font-display text-xl font-semibold">{property.bedrooms}</p><p className="mt-1 text-xs text-[#69777a]">{property.bedrooms === 1 ? "Bedroom" : "Bedrooms"}</p></div>}
              {property.bathrooms !== null && <div className="min-w-24 rounded-xl border border-[#e4dfd5] bg-white px-4 py-3"><p className="font-display text-xl font-semibold">{property.bathrooms}</p><p className="mt-1 text-xs text-[#69777a]">{property.bathrooms === 1 ? "Bathroom" : "Bathrooms"}</p></div>}
              {property.size_sqm !== null && <div className="min-w-24 rounded-xl border border-[#e4dfd5] bg-white px-4 py-3"><p className="font-display text-xl font-semibold">{Number(property.size_sqm).toLocaleString()}</p><p className="mt-1 text-xs text-[#69777a]">Floor area · m²</p></div>}
            </div>
          </div>
        </header>

        <nav aria-label="Property details" className="sticky top-0 z-10 -mx-5 mt-5 border-y border-[#e7e2d8] bg-[#f7f5ef]/95 px-5 py-3 backdrop-blur sm:-mx-8 sm:px-8 lg:-mx-10 lg:px-10">
          <div className="mx-auto flex max-w-7xl gap-2 overflow-x-auto pb-1" >
            {sections.map(([anchor, label]) => <a key={anchor} href={`#${anchor}`} className={`${sectionLinkClass} shrink-0`}>{label}</a>)}
          </div>
        </nav>

        <div className="mt-7 grid items-start gap-5 lg:grid-cols-[minmax(0,1fr)_18rem] lg:gap-7">
          <div className="space-y-5 sm:space-y-7">
            <section aria-labelledby="description-title" className={cardClass}>
              <SectionTitle id="description-title" eyebrow="About this property">Property description</SectionTitle>
              {property.description ? <p className="mt-5 whitespace-pre-line text-sm leading-7 text-[#526165] sm:text-base">{property.description}</p> : <EmptyState>No description has been provided for this listing.</EmptyState>}
            </section>

            <section aria-labelledby="specifications-title" className={cardClass}>
              <SectionTitle id="specifications-title" eyebrow="At a glance">Property overview</SectionTitle>
              {overviewItems.length > 0 ? <dl className="mt-6 grid gap-x-8 gap-y-5 sm:grid-cols-2">{overviewItems.map(([label, value]) => <div key={label} className="border-b border-[#efede7] pb-4"><dt className="text-xs font-semibold uppercase tracking-[0.1em] text-[#748084]">{label}</dt><dd className="mt-1.5 break-words text-sm font-medium text-[#263c42]">{value}</dd></div>)}</dl> : <EmptyState>No additional property attributes are available.</EmptyState>}
            </section>

            <section id="reports" aria-labelledby="reports-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="reports-title" eyebrow="Condition information">Structural reports</SectionTitle>
              {details.reports.length ? <div className="mt-6 space-y-5">{details.reports.map((report) => <article key={report.id} className="rounded-xl border border-[#e9e5dc] bg-[#fcfbf8] p-4 sm:p-5"><div className="flex flex-wrap items-start justify-between gap-3"><div><h3 className="font-display text-xl font-semibold text-[#203c32]">Available structural report</h3><p className="mt-1 text-xs font-medium text-[#6b7778]">Related disclosure is marked verified for public display.</p></div><span className="rounded-full bg-[#e8eee8] px-3 py-1 text-xs font-semibold text-[#476451]">Record available</span></div><dl className="mt-5 grid gap-4 sm:grid-cols-2">{formatDate(report.inspection_date) && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Inspection date</dt><dd className="mt-1 text-sm text-[#263c42]">{formatDate(report.inspection_date)}</dd></div>}{report.inspector_name && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Inspector / organization</dt><dd className="mt-1 text-sm text-[#263c42]">{report.inspector_name}</dd></div>}</dl>{report.issues.length ? <div className="mt-5 border-t border-[#e9e5dc] pt-5"><h4 className="text-sm font-semibold text-[#263c42]">Recorded findings</h4><ul className="mt-3 space-y-3">{report.issues.map((issue) => <li key={issue.id} className="rounded-lg bg-white p-4"><div className="flex flex-wrap items-center justify-between gap-2"><p className="font-semibold text-[#263c42]">{issue.title}</p><span className="rounded-full bg-[#f3eee1] px-2.5 py-1 text-xs font-medium text-[#725810]">{issue.severity.toLowerCase()} · {issue.resolved ? "Resolved" : "Unresolved"}</span></div>{issue.description && <p className="mt-2 text-sm leading-6 text-[#58676a]">{issue.description}</p>}</li>)}</ul></div> : <p className="mt-5 border-t border-[#e9e5dc] pt-4 text-sm leading-6 text-[#58676a]">No findings are recorded in the public report data. This does not mean that the property passed an inspection.</p>}</article>)}</div> : <EmptyState>No public structural report is available. This is not an inspection result.</EmptyState>}
              {details.reports.length > 0 && <p className="mt-5 text-xs leading-5 text-[#69777a]">A verified disclosure allows this information to be shown publicly; it does not mean the property passed inspection. Report scores are omitted because the database does not define what the score scale means.</p>}
            </section>

            <section id="disclosures" aria-labelledby="disclosures-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="disclosures-title" eyebrow="Public records">Disclosures</SectionTitle>
              {details.disclosures.length ? <div className="mt-6 space-y-4">{details.disclosures.map((disclosure) => <article key={disclosure.id} className="rounded-xl border border-[#e9e5dc] bg-[#fcfbf8] p-4 sm:p-5"><div className="flex flex-wrap items-center justify-between gap-3"><h3 className="font-semibold text-[#263c42]">Verified disclosure</h3><span className="rounded-full bg-[#e8eee8] px-3 py-1 text-xs font-semibold text-[#476451]">Verified</span></div>{formatDate(disclosure.disclosure_date) && <p className="mt-3 text-xs text-[#748084]">Disclosure date: {formatDate(disclosure.disclosure_date)}</p>}{disclosure.disclosure_statement && <p className="mt-4 whitespace-pre-line text-sm leading-6 text-[#58676a]">{disclosure.disclosure_statement}</p>}</article>)}</div> : <EmptyState>No verified disclosure is available for public display.</EmptyState>}
            </section>

            <section id="history" aria-labelledby="history-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="history-title" eyebrow="Property background">Builder and history</SectionTitle>
              {details.builder ? <div className="mt-6"><h3 className="font-semibold text-[#263c42]">Builder information</h3><dl className="mt-4 grid gap-4 sm:grid-cols-2">{details.builder.builder_name && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Builder</dt><dd className="mt-1 text-sm text-[#263c42]">{details.builder.builder_name}</dd></div>}{details.builder.builder_license && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Builder license</dt><dd className="mt-1 text-sm text-[#263c42]">{details.builder.builder_license}</dd></div>}{details.builder.architect_name && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Architect</dt><dd className="mt-1 text-sm text-[#263c42]">{details.builder.architect_name}</dd></div>}{details.builder.completion_year !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Completion year</dt><dd className="mt-1 text-sm text-[#263c42]">{details.builder.completion_year}</dd></div>}<div><dt className="text-xs uppercase tracking-wide text-[#748084]">Plans available</dt><dd className="mt-1 text-sm text-[#263c42]">{details.builder.plans_available ? "Yes" : "No"}</dd></div></dl></div> : <EmptyState>No public builder record is available.</EmptyState>}
              <div className="mt-6 border-t border-[#efede7] pt-6"><h3 className="font-semibold text-[#263c42]">Occupancy history</h3>{details.occupancy.length ? <ol className="mt-4 space-y-3">{details.occupancy.map((record) => <li key={record.id} className="rounded-xl bg-[#faf9f5] p-4"><p className="font-medium text-[#263c42]">{record.occupancy_type}</p><p className="mt-1 text-sm text-[#58676a]">{formatDate(record.occupied_from) ?? "Start date not provided"}{record.occupied_to ? ` – ${formatDate(record.occupied_to) ?? "End date unavailable"}` : " – End date not provided"}</p></li>)}</ol> : <EmptyState>No public occupancy history is available.</EmptyState>}</div>
            </section>

            <section id="agent" aria-labelledby="agent-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="agent-title" eyebrow="Listing contact">Agent</SectionTitle>
              {details.agent ? <div className="mt-6 flex flex-wrap items-center justify-between gap-4 rounded-xl bg-[#faf9f5] p-4"><div><h3 className="font-display text-xl font-semibold text-[#203c32]">{details.agent.display_name}</h3><p className="mt-1 text-sm text-[#69777a]">Public agent profile</p></div><Link href="/agents" className="inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] bg-white px-4 text-sm font-semibold text-[#365c49] hover:bg-[#f4f6f1] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse agent directory</Link></div> : <EmptyState>No public agent profile is available for this listing.</EmptyState>}
            </section>

            <section id="documents" aria-labelledby="documents-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="documents-title" eyebrow="Available files">Documents</SectionTitle>
              {details.documents.length ? <ul className="mt-6 divide-y divide-[#efede7]">{details.documents.map((document) => <li key={document.id} className="flex flex-wrap items-center justify-between gap-3 py-4"><div><p className="font-medium text-[#263c42]">{document.document_name}</p><p className="mt-1 text-xs text-[#748084]">{document.document_type} · public file</p></div><div className="flex items-center gap-4"><span className="text-xs text-[#748084]">Added {formatDate(document.created_at) ?? "date unavailable"}</span><a href={document.download_url} target="_blank" rel="noreferrer" className="inline-flex min-h-10 items-center rounded-lg border border-[#d8d4ca] bg-white px-3 text-xs font-semibold text-[#365c49] hover:bg-[#f4f6f1] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">View PDF</a></div></li>)}</ul> : <EmptyState>No public document records are available.</EmptyState>}
            </section>

            {(property.listing_type === "RENT" || property.listing_type === "BOTH") && <section id="rental" aria-labelledby="rental-title" className={`${cardClass} scroll-mt-28`}>
              <SectionTitle id="rental-title" eyebrow="Rental listing">Rental details</SectionTitle>
              {details.rental ? <dl className="mt-6 grid gap-4 sm:grid-cols-2">{details.rental.deposit_amount !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Deposit</dt><dd className="mt-1 text-sm text-[#263c42]">{formatAmount(details.rental.deposit_amount)} <span className="text-xs text-[#69777a]">Currency not specified</span></dd></div>}{details.rental.lease_duration_months !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Lease duration</dt><dd className="mt-1 text-sm text-[#263c42]">{details.rental.lease_duration_months} months</dd></div>}{details.rental.pets_allowed !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Pets allowed</dt><dd className="mt-1 text-sm text-[#263c42]">{displayBoolean(details.rental.pets_allowed)}</dd></div>}{details.rental.utilities_included !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Utilities included</dt><dd className="mt-1 text-sm text-[#263c42]">{displayBoolean(details.rental.utilities_included)}</dd></div>}{details.rental.parking_available !== null && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Parking available</dt><dd className="mt-1 text-sm text-[#263c42]">{displayBoolean(details.rental.parking_available)}</dd></div>}{formatDate(details.rental.availability_date) && <div><dt className="text-xs uppercase tracking-wide text-[#748084]">Available from</dt><dd className="mt-1 text-sm text-[#263c42]">{formatDate(details.rental.availability_date)}</dd></div>}</dl> : <EmptyState>No public rental terms are available for this listing.</EmptyState>}
            </section>}
          </div>

          <aside className="space-y-4 lg:sticky lg:top-24">
            <div className="rounded-2xl border border-[#e4dfd5] bg-white p-5 shadow-[0_8px_24px_rgba(11,31,38,0.04)]">
              <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">Listing summary</p>
              <p className="mt-2 font-display text-2xl font-semibold text-[#172f35]">{formatPrice(property)}</p>
              <p className="mt-2 text-sm text-[#58676a]">{formatListingType(property.listing_type)}{property.property_type ? ` · ${property.property_type}` : ""}</p>
              {location && <p className="mt-3 border-t border-[#efede7] pt-3 text-sm leading-6 text-[#58676a]">{location}</p>}

              {/* Contact Agent button */}
              <button
                type="button"
                className="mt-4 inline-flex min-h-11 w-full items-center justify-center rounded-lg bg-[#1a3d2b] px-4 text-sm font-semibold text-white transition-colors hover:bg-[#153324] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                Contact Agent
              </button>

              {/* Save Property button */}
              <button
                type="button"
                className="mt-2 inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-lg border border-[#d8d4ca] bg-white px-4 text-sm font-semibold text-[#263c42] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                <svg className="h-4 w-4 text-[#914b3e]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z" />
                </svg>
                Save Property
              </button>

              <Link href="/properties" className="mt-3 inline-flex min-h-11 w-full items-center justify-center rounded-lg border border-[#d8d4ca] px-4 text-sm font-semibold text-[#263c42] transition-colors hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
            </div>
            <p className="rounded-xl border border-[#eadfbf] bg-[#fff8e6] p-4 text-xs leading-5 text-[#665528]">Property details are shown from the published listing and public records currently available.</p>
          </aside>
        </div>
      </div>
      <Footer />
    </main>
  );
}
