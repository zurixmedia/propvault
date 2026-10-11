import Link from "next/link";
import { getPublishedProperties } from "@/lib/data/properties";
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

export default async function PropertiesPage() {
  const properties = await getPublishedProperties();

  return (
    <main className="min-h-screen px-6 py-16">
      <div className="mx-auto max-w-7xl">
        <h1 className="font-display text-5xl">Properties</h1>
        <p className="mt-4 text-white/70">Browse disclosed properties.</p>

        {properties.length === 0 ? (
          <div className="mt-12 rounded-xl border border-white/10 bg-white/[0.02] p-12 text-center">
            <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full border border-white/10 bg-white/5 text-white/50">
              <svg
                className="h-6 w-6"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
                aria-hidden="true"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={1.5}
                  d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"
                />
              </svg>
            </div>
            <h2 className="mt-4 font-display text-2xl font-semibold text-[var(--pv-cream)]">
              No Published Properties
            </h2>
            <p className="mx-auto mt-2 max-w-md text-sm text-white/70">
              There are currently no disclosed properties available for viewing. Please check back later.
            </p>
          </div>
        ) : (
          <div className="mt-10 grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
            {properties.map((property) => {
              const location = formatLocation(property);
              const priceDisplay = formatPrice(property);
              const hasSpecs =
                property.bedrooms !== null ||
                property.bathrooms !== null ||
                property.size_sqm !== null;

              return (
                <Link
                  key={property.id}
                  href={`/properties/${property.id}`}
                  className="group flex flex-col justify-between rounded-xl border border-white/10 bg-white/[0.03] p-6 transition-colors hover:border-white/20 hover:bg-white/[0.05]"
                >
                  <div>
                    <div className="flex items-center justify-between gap-3">
                      <span className="font-data text-xs uppercase tracking-wider text-white/50">
                        {property.property_type || "Property"}
                      </span>
                      <span className="rounded-full border border-[var(--pv-gold)]/30 bg-[var(--pv-gold)]/10 px-2.5 py-0.5 font-data text-xs uppercase tracking-wide text-[var(--pv-gold)]">
                        {formatListingType(property.listing_type)}
                      </span>
                    </div>

                    <h2 className="mt-3 font-display text-2xl font-semibold leading-snug text-[var(--pv-cream)] transition-colors group-hover:text-[var(--pv-gold-light)]">
                      {property.title}
                    </h2>

                    {location && (
                      <p className="mt-2 flex items-center gap-1.5 text-sm text-white/70">
                        <svg
                          className="h-4 w-4 shrink-0 text-white/40"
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

                    <p className="mt-4 font-display text-2xl font-semibold text-[var(--pv-gold-light)]">
                      {priceDisplay}
                    </p>

                    {property.description && (
                      <p className="mt-3 line-clamp-2 text-sm text-white/60">
                        {property.description}
                      </p>
                    )}
                  </div>

                  {hasSpecs && (
                    <div className="mt-6 flex items-center gap-4 border-t border-white/10 pt-4 font-data text-xs text-white/60">
                      {property.bedrooms !== null && (
                        <span>
                          {property.bedrooms} {property.bedrooms === 1 ? "bed" : "beds"}
                        </span>
                      )}
                      {property.bathrooms !== null && (
                        <span>
                          {property.bathrooms} {property.bathrooms === 1 ? "bath" : "baths"}
                        </span>
                      )}
                      {property.size_sqm !== null && (
                        <span>{Number(property.size_sqm).toLocaleString()} m²</span>
                      )}
                    </div>
                  )}
                </Link>
              );
            })}
          </div>
        )}
      </div>
    </main>
  );
}
