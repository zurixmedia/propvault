import Link from "next/link";
import PropertyCard from "@/app/components/properties/PropertyCard";
import { getPublishedProperties } from "@/lib/data/properties";

type SearchParams = {
  q?: string | string[];
  type?: string | string[];
};

function firstValue(value: string | string[] | undefined): string {
  return Array.isArray(value) ? (value[0] ?? "") : (value ?? "");
}

export default async function PropertiesPage({
  searchParams,
}: {
  searchParams: Promise<SearchParams>;
}) {
  const params = await searchParams;
  const city = firstValue(params.q).trim().slice(0, 100);
  const selectedType = firstValue(params.type);
  const listingType =
    selectedType === "SALE" || selectedType === "RENT"
      ? selectedType
      : undefined;
  const properties = await getPublishedProperties({ city, listingType });
  const hasFilters = Boolean(city || listingType);

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <div className="mx-auto max-w-7xl px-5 py-10 sm:px-8 sm:py-14 lg:px-10">
        <div className="max-w-3xl">
          <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[#806316]">
            Property discovery
          </p>
          <h1 className="mt-3 font-display text-4xl font-semibold tracking-tight sm:text-5xl">
            Find a place that fits.
          </h1>
          <p className="mt-3 text-base leading-7 text-[#58676a]">
            Explore published homes by city and listing type.
          </p>
        </div>

        <form
          action="/properties"
          method="get"
          role="search"
          aria-label="Filter properties"
          className="mt-8 grid gap-4 rounded-2xl border border-[#e6e1d7] bg-white p-4 shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:grid-cols-[minmax(0,1fr)_minmax(11rem,0.45fr)_auto] sm:items-end sm:p-5"
        >
          <div>
            <label
              htmlFor="property-city"
              className="mb-2 block text-sm font-semibold text-[#263c42]"
            >
              City
            </label>
            <input
              id="property-city"
              name="q"
              type="search"
              maxLength={100}
              defaultValue={city}
              placeholder="Search by city"
              className="min-h-12 w-full rounded-lg border border-[#d8d4cc] bg-white px-4 text-sm text-[#0b1f26] placeholder:text-[#788487] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            />
          </div>

          <div>
            <label
              htmlFor="property-type"
              className="mb-2 block text-sm font-semibold text-[#263c42]"
            >
              Listing type
            </label>
            <select
              id="property-type"
              name="type"
              defaultValue={listingType ?? ""}
              className="min-h-12 w-full rounded-lg border border-[#d8d4cc] bg-white px-4 text-sm text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            >
              <option value="">For sale or rent</option>
              <option value="SALE">For sale</option>
              <option value="RENT">For rent</option>
            </select>
          </div>

          <div className="flex flex-wrap gap-3 sm:justify-end">
            <button
              type="submit"
              className="min-h-12 flex-1 rounded-lg bg-[#0b1f26] px-6 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] sm:flex-none"
            >
              Apply filters
            </button>
            {hasFilters && (
              <Link
                href="/properties"
                className="inline-flex min-h-12 flex-1 items-center justify-center rounded-lg border border-[#d8d4cc] px-5 text-sm font-semibold text-[#263c42] hover:bg-[#f7f5ef] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] sm:flex-none"
              >
                Reset
              </Link>
            )}
          </div>
        </form>

        <section
          aria-labelledby="property-results-heading"
          aria-live="polite"
          className="mt-10"
        >
          <div className="flex flex-wrap items-end justify-between gap-3">
            <div>
              <h2
                id="property-results-heading"
                className="font-display text-2xl font-semibold"
              >
                {hasFilters ? "Matching properties" : "Published properties"}
              </h2>
              <p className="mt-1 text-sm text-[#68777a]">
                {properties.length}{" "}
                {properties.length === 1 ? "listing" : "listings"}
                {city ? ` in or near ${city}` : ""}
                {listingType === "SALE" ? " for sale" : ""}
                {listingType === "RENT" ? " for rent" : ""}
              </p>
            </div>
            {hasFilters && (
              <div className="flex flex-wrap gap-2" aria-label="Active filters">
                {city && (
                  <span className="rounded-full border border-[#d8d4cc] bg-white px-3 py-1.5 text-xs font-medium text-[#46585c]">
                    City: {city}
                  </span>
                )}
                {listingType && (
                  <span className="rounded-full border border-[#d8d4cc] bg-white px-3 py-1.5 text-xs font-medium text-[#46585c]">
                    {listingType === "SALE" ? "For sale" : "For rent"}
                  </span>
                )}
              </div>
            )}
          </div>

          {properties.length > 0 ? (
            <div className="mt-6 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
              {properties.map((property) => (
                <PropertyCard key={property.id} property={property} />
              ))}
            </div>
          ) : (
            <div className="mt-6 rounded-2xl border border-dashed border-[#d6d0c4] bg-white/70 px-6 py-12 text-center sm:px-10">
              <h3 className="font-display text-2xl font-semibold">
                {hasFilters
                  ? "No properties match those filters"
                  : "No published properties yet"}
              </h3>
              <p className="mx-auto mt-3 max-w-lg text-sm leading-6 text-[#58676a]">
                {hasFilters
                  ? "Try another city or listing type, or reset your search to see all published properties."
                  : "There are no published listings available right now. Please check back soon."}
              </p>
              {hasFilters && (
                <Link
                  href="/properties"
                  className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
                >
                  Reset filters
                </Link>
              )}
            </div>
          )}
        </section>
      </div>
    </main>
  );
}
