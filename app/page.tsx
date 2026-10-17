import Link from "next/link";
import PropertyCard from "@/app/components/properties/PropertyCard";
import { getPublishedProperties } from "@/lib/data/properties";

export default async function Home() {
  const properties = await getPublishedProperties({ limit: 3 });

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <section className="border-b border-[#e8e3d9]">
        <div className="mx-auto grid max-w-7xl gap-10 px-5 py-14 sm:px-8 sm:py-20 lg:grid-cols-[1.05fr_0.95fr] lg:items-center lg:gap-16 lg:px-10 lg:py-24">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[#806316]">
              Find your next place with clarity
            </p>
            <h1 className="mt-5 max-w-2xl font-display text-4xl font-semibold leading-[1.08] tracking-tight sm:text-5xl lg:text-6xl">
              A better-informed move starts here.
            </h1>
            <p className="mt-5 max-w-xl text-base leading-7 text-[#58676a] sm:text-lg">
              Explore real property listings with the details you need to take
              your next step with confidence.
            </p>
          </div>

          <div className="rounded-2xl border border-[#e6e1d7] bg-white p-5 shadow-[0_18px_50px_rgba(11,31,38,0.08)] sm:p-7">
            <h2 className="font-display text-xl font-semibold">
              Start your search
            </h2>
            <form action="/properties" method="get" role="search" className="mt-5">
              <label
                htmlFor="home-city"
                className="mb-2 block text-sm font-medium text-[#263c42]"
              >
                City
              </label>
              <div className="flex flex-col gap-3 sm:flex-row">
                <input
                  id="home-city"
                  name="q"
                  type="search"
                  placeholder="Where would you like to live?"
                  className="min-h-12 min-w-0 flex-1 rounded-lg border border-[#d8d4cc] bg-white px-4 text-sm text-[#0b1f26] placeholder:text-[#788487] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
                />
                <button
                  type="submit"
                  className="min-h-12 rounded-lg bg-[#0b1f26] px-6 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
                >
                  Search properties
                </button>
              </div>
            </form>
            <div className="mt-5 flex flex-wrap gap-3">
              <Link
                href="/properties?type=SALE"
                className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4cc] px-4 text-sm font-semibold text-[#263c42] transition-colors hover:border-[#9b7618] hover:bg-[#faf7ef] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                Explore homes for sale
              </Link>
              <Link
                href="/properties?type=RENT"
                className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4cc] px-4 text-sm font-semibold text-[#263c42] transition-colors hover:border-[#9b7618] hover:bg-[#faf7ef] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                Explore rentals
              </Link>
            </div>
            <p className="mt-4 text-xs leading-5 text-[#68777a]">
              Search by city, then narrow by sale or rent on the listings page.
            </p>
          </div>
        </div>
      </section>

      <section
        aria-labelledby="recent-properties-heading"
        className="mx-auto max-w-7xl px-5 py-14 sm:px-8 sm:py-16 lg:px-10"
      >
        <div className="flex flex-wrap items-end justify-between gap-4">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">
              Recently listed
            </p>
            <h2
              id="recent-properties-heading"
              className="mt-2 font-display text-3xl font-semibold sm:text-4xl"
            >
              Places to explore
            </h2>
          </div>
          <Link
            href="/properties"
            className="inline-flex min-h-10 items-center font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
          >
            View all properties
          </Link>
        </div>

        {properties.length > 0 ? (
          <div className="mt-8 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {properties.map((property) => (
              <PropertyCard key={property.id} property={property} />
            ))}
          </div>
        ) : (
          <div className="mt-8 rounded-2xl border border-dashed border-[#d6d0c4] bg-white/70 px-6 py-12 text-center sm:px-10">
            <p className="font-display text-2xl font-semibold">
              New listings are on their way
            </p>
            <p className="mx-auto mt-3 max-w-lg text-sm leading-6 text-[#58676a]">
              There are no published properties to feature right now. Check the
              listings page again soon.
            </p>
            <Link
              href="/properties"
              className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            >
              Browse all properties
            </Link>
          </div>
        )}
      </section>

      <section className="border-t border-[#e8e3d9] bg-[#efede6]">
        <div className="mx-auto grid max-w-7xl gap-6 px-5 py-12 sm:px-8 md:grid-cols-3 md:gap-10 lg:px-10">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">
              Built around better information
            </p>
            <h2 className="mt-2 font-display text-2xl font-semibold">
              Know more as you browse.
            </h2>
          </div>
          <p className="text-sm leading-6 text-[#58676a]">
            Property details and disclosure information belong together. Propvault
            is designed to make the available listing information easier to
            understand before you make a decision.
          </p>
          <div className="flex items-center md:justify-end">
            <Link
              href="/how-it-works"
              className="inline-flex min-h-11 items-center rounded-lg border border-[#c9c4b9] px-4 text-sm font-semibold text-[#263c42] hover:border-[#9b7618] hover:bg-white/60 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            >
              How Propvault works
            </Link>
          </div>
        </div>
      </section>
    </main>
  );
}
