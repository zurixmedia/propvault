import Link from "next/link";
import Image from "next/image";
import type { Property } from "@/lib/types/property";

function formatAmount(amount: number): string {
  return new Intl.NumberFormat("en-NG", {
    maximumFractionDigits: 0,
  }).format(amount);
}

function getPrice(property: Property): string[] {
  if (property.listing_type === "RENT") {
    return property.rent_price === null
      ? ["Price on request"]
      : [`${formatAmount(property.rent_price)} / month`];
  }

  if (property.listing_type === "SALE") {
    return property.price === null
      ? ["Price on request"]
      : [formatAmount(property.price)];
  }

  const prices: string[] = [];
  if (property.price !== null) {
    prices.push(`${formatAmount(property.price)} sale`);
  }
  if (property.rent_price !== null) {
    prices.push(`${formatAmount(property.rent_price)} / month`);
  }

  return prices.length > 0 ? prices : ["Price on request"];
}

function getLocation(property: Property): string {
  const location = [property.city, property.state, property.country].filter(
    (part): part is string => Boolean(part),
  );

  return location.length > 0 ? location.join(", ") : "Location not provided";
}

function getListingLabel(property: Property): string {
  switch (property.listing_type) {
    case "SALE":
      return "For sale";
    case "RENT":
      return "For rent";
    case "BOTH":
      return "Sale or rent";
  }
}

export default function PropertyCard({ property }: { property: Property & { primaryImage?: { url: string; altText: string | null } | null } }) {
  const prices = getPrice(property);
  const facts = [
    property.bedrooms !== null
      ? `${property.bedrooms} ${property.bedrooms === 1 ? "bed" : "beds"}`
      : null,
    property.bathrooms !== null
      ? `${property.bathrooms} ${property.bathrooms === 1 ? "bath" : "baths"}`
      : null,
    property.size_sqm !== null
      ? `${new Intl.NumberFormat("en-NG", {
          maximumFractionDigits: 0,
        }).format(property.size_sqm)} m²`
      : null,
  ].filter((fact): fact is string => fact !== null);

  return (
    <article className="group overflow-hidden rounded-2xl border border-[#e6e2d9] bg-white shadow-[0_8px_24px_rgba(11,31,38,0.04)] transition-shadow hover:shadow-[0_14px_36px_rgba(11,31,38,0.10)]">
      <Link
        href={`/properties/${property.id}`}
        className="block rounded-2xl focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
        aria-label={`View ${property.title}, ${getListingLabel(property)}`}
      >
        <div className="relative flex aspect-[16/10] flex-col items-center justify-center gap-3 overflow-hidden bg-[#ece9e1] text-[#59676a]">
          {property.primaryImage ? <Image src={property.primaryImage.url} alt={property.primaryImage.altText || `${property.title} property photograph`} fill unoptimized sizes="(max-width: 640px) 100vw, (max-width: 1024px) 50vw, 33vw" className="object-cover transition-transform duration-500 group-hover:scale-[1.025]" /> : <>
          <svg
            className="h-10 w-10 text-[#859092]"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            strokeWidth="1.4"
            aria-hidden="true"
          >
            <path d="m3 10 9-7 9 7v10a1 1 0 0 1-1 1h-6v-7h-4v7H4a1 1 0 0 1-1-1V10Z" />
          </svg>
          <span className="text-xs font-medium tracking-wide">
            Photography unavailable
          </span>
          </>}
        </div>

        <div className="p-5 sm:p-6">
          <div className="flex items-start justify-between gap-3">
            <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#68777a]">
              {property.property_type || "Property"}
            </p>
            <span className="shrink-0 rounded-full bg-[#f4edda] px-3 py-1 text-xs font-semibold text-[#765c15]">
              {getListingLabel(property)}
            </span>
          </div>

          <h3 className="mt-3 line-clamp-2 font-display text-xl font-semibold leading-snug text-[#0b1f26] group-hover:text-[#755811]">
            {property.title}
          </h3>

          <p className="mt-2 flex items-start gap-2 text-sm text-[#58676a]">
            <svg
              className="mt-0.5 h-4 w-4 shrink-0"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="1.6"
              aria-hidden="true"
            >
              <path d="M20 10c0 5-8 11-8 11S4 15 4 10a8 8 0 1 1 16 0Z" />
              <circle cx="12" cy="10" r="2.5" />
            </svg>
            <span>{getLocation(property)}</span>
          </p>

          <div className="mt-5 border-t border-[#eeeae2] pt-4">
            <p className="font-display text-xl font-semibold text-[#0b1f26]">
              {prices.join(" · ")}
            </p>
            {prices[0] !== "Price on request" && (
              <p className="mt-1 text-xs text-[#68777a]">
                Currency not specified in listing data
              </p>
            )}
          </div>

          {facts.length > 0 && (
            <ul
              className="mt-4 flex flex-wrap gap-x-4 gap-y-2 text-xs text-[#58676a]"
              aria-label="Property facts"
            >
              {facts.map((fact) => (
                <li key={fact}>{fact}</li>
              ))}
            </ul>
          )}
        </div>
      </Link>
    </article>
  );
}
