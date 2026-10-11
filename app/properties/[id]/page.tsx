import Link from "next/link";
import { notFound } from "next/navigation";
import { getPublishedPropertyById, isValidUuid } from "@/lib/data/properties";
import type { Property, ListingType } from "@/lib/types/property";

function formatListingType(type: ListingType): string {
  switch (type) {
    case "SALE":
      return "For Sale";
    case "RENT":
      return "For Rent";
    case "BOTH":
      return "Sale & Rent";
    default:
      return type;
  }
}

function formatCurrency(amount: number): string {
  return new Intl.NumberFormat("en-US", {
    style: "currency",
    currency: "USD",
    maximumFractionDigits: 0,
  }).format(amount);
}

function formatPrice(property: Property): string {
  if (property.listing_type === "RENT") {
    return property.rent_price !== null
      ? `${formatCurrency(property.rent_price)} / mo`
      : "Rent on inquiry";
  }

  if (property.listing_type === "SALE") {
    return property.price !== null
      ? formatCurrency(property.price)
      : "Price on inquiry";
  }

  // ListingType === "BOTH"
  if (property.price !== null && property.rent_price !== null) {
    return `${formatCurrency(property.price)} · ${formatCurrency(property.rent_price)} / mo`;
  }
  if (property.price !== null) {
    return formatCurrency(property.price);
  }
  if (property.rent_price !== null) {
    return `${formatCurrency(property.rent_price)} / mo`;
  }
  return "Price on inquiry";
}

function formatLocation(property: Property): string | null {
  const parts = [property.address, property.city, property.state, property.country].filter(Boolean);
  return parts.length > 0 ? parts.join(", ") : null;
}

export default async function PropertyDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;

  if (!isValidUuid(id)) {
    notFound();
  }

  const property = await getPublishedPropertyById(id);

  if (!property) {
    notFound();
  }

  const location = formatLocation(property);
  const priceDisplay = formatPrice(property);
  const listedDate = property.created_at
    ? new Date(property.created_at).toLocaleDateString("en-US", {
        year: "numeric",
        month: "long",
        day: "numeric",
      })
    : null;

  return (
    <main className="min-h-screen px-6 py-16">
      <div className="mx-auto max-w-4xl">
        <Link
          href="/properties"
          className="inline-flex items-center gap-2 text-sm text-white/60 transition-colors hover:text-white"
        >
          <svg
            className="h-4 w-4"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
            aria-hidden="true"
          >
            <path
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={2}
              d="M10 19l-7-7m0 0l7-7m-7 7h18"
            />
          </svg>
          Back to Properties
        </Link>

        {/* Header Block */}
        <div className="mt-8">
          <div className="flex flex-wrap items-center gap-3">
            <span className="font-data text-xs uppercase tracking-wider text-white/50">
              {property.property_type || "Property"}
            </span>
            <span className="rounded-full border border-[var(--pv-gold)]/30 bg-[var(--pv-gold)]/10 px-3 py-0.5 font-data text-xs uppercase tracking-wide text-[var(--pv-gold)]">
              {formatListingType(property.listing_type)}
            </span>
            <span className="rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3 py-0.5 font-data text-xs uppercase tracking-wide text-emerald-400">
              Disclosed
            </span>
          </div>

          <h1 className="mt-4 font-display text-4xl font-bold leading-tight text-[var(--pv-cream)] sm:text-5xl">
            {property.title}
          </h1>

          {location && (
            <p className="mt-3 flex items-center gap-2 text-base text-white/70">
              <svg
                className="h-5 w-5 shrink-0 text-white/40"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
                aria-hidden="true"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={1.5}
                  d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z"
                />
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={1.5}
                  d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"
                />
              </svg>
              <span>{location}</span>
            </p>
          )}
        </div>

        {/* Pricing & Key Metrics Bar */}
        <div className="mt-8 rounded-xl border border-white/10 bg-white/[0.03] p-6 sm:p-8">
          <div className="flex flex-col gap-6 sm:flex-row sm:items-center sm:justify-between">
            <div>
              <p className="font-data text-xs uppercase tracking-wider text-white/50">
                Listing Price
              </p>
              <p className="mt-1 font-display text-3xl font-semibold text-[var(--pv-gold-light)] sm:text-4xl">
                {priceDisplay}
              </p>
            </div>

            <div className="flex flex-wrap items-center gap-6 border-t border-white/10 pt-4 font-data text-sm text-white/70 sm:border-t-0 sm:pt-0">
              {property.bedrooms !== null && (
                <div>
                  <span className="block text-xl font-semibold text-[var(--pv-cream)]">
                    {property.bedrooms}
                  </span>
                  <span className="text-xs text-white/50">
                    {property.bedrooms === 1 ? "Bedroom" : "Bedrooms"}
                  </span>
                </div>
              )}

              {property.bathrooms !== null && (
                <div>
                  <span className="block text-xl font-semibold text-[var(--pv-cream)]">
                    {property.bathrooms}
                  </span>
                  <span className="text-xs text-white/50">
                    {property.bathrooms === 1 ? "Bathroom" : "Bathrooms"}
                  </span>
                </div>
              )}

              {property.size_sqm !== null && (
                <div>
                  <span className="block text-xl font-semibold text-[var(--pv-cream)]">
                    {Number(property.size_sqm).toLocaleString()} m²
                  </span>
                  <span className="text-xs text-white/50">Floor Area</span>
                </div>
              )}
            </div>
          </div>
        </div>

        {/* Description Section */}
        {property.description && (
          <section className="mt-8 rounded-xl border border-white/10 bg-white/[0.02] p-6 sm:p-8">
            <h2 className="font-display text-xl font-semibold text-[var(--pv-cream)]">
              Property Description
            </h2>
            <div className="mt-4 whitespace-pre-line text-sm leading-relaxed text-white/80">
              {property.description}
            </div>
          </section>
        )}

        {/* Property Specifications Overview */}
        <section className="mt-8 rounded-xl border border-white/10 bg-white/[0.02] p-6 sm:p-8">
          <h2 className="font-display text-xl font-semibold text-[var(--pv-cream)]">
            Property Overview
          </h2>

          <dl className="mt-6 grid grid-cols-1 gap-x-6 gap-y-4 font-data text-sm sm:grid-cols-2">
            <div>
              <dt className="text-xs uppercase text-white/50">Property Type</dt>
              <dd className="mt-1 font-sans text-white/90">
                {property.property_type || "Standard"}
              </dd>
            </div>

            <div>
              <dt className="text-xs uppercase text-white/50">Listing Type</dt>
              <dd className="mt-1 font-sans text-white/90">
                {formatListingType(property.listing_type)}
              </dd>
            </div>

            {property.address && (
              <div>
                <dt className="text-xs uppercase text-white/50">Street Address</dt>
                <dd className="mt-1 font-sans text-white/90">{property.address}</dd>
              </div>
            )}

            {(property.city || property.state) && (
              <div>
                <dt className="text-xs uppercase text-white/50">City / State</dt>
                <dd className="mt-1 font-sans text-white/90">
                  {[property.city, property.state].filter(Boolean).join(", ")}
                </dd>
              </div>
            )}

            {property.country && (
              <div>
                <dt className="text-xs uppercase text-white/50">Country</dt>
                <dd className="mt-1 font-sans text-white/90">{property.country}</dd>
              </div>
            )}

            {listedDate && (
              <div>
                <dt className="text-xs uppercase text-white/50">Date Listed</dt>
                <dd className="mt-1 font-sans text-white/90">{listedDate}</dd>
              </div>
            )}
          </dl>
        </section>
      </div>
    </main>
  );
}
