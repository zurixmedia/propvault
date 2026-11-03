"use client";

import Image from "next/image";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState, type FormEvent } from "react";

export default function Hero() {
  const router = useRouter();
  const [searchQuery, setSearchQuery] = useState("");

  function handleSearch(e: FormEvent) {
    e.preventDefault();
    const query = searchQuery.trim();
    if (query) {
      router.push(`/properties?q=${encodeURIComponent(query)}`);
    } else {
      router.push("/properties");
    }
  }

  return (
    <section
        aria-labelledby="hero-heading"
        className="relative -mt-16 w-full overflow-hidden bg-gradient-to-b from-[#eaf2fc] via-[#f7f8fa] to-[#f7f5ef] pb-14 pt-28 sm:pb-20 sm:pt-36 lg:pb-28 lg:pt-40"
      >
        {/* Background Villa Graphic on Right Side - matches reference image exactly */}
        <div
          className="pointer-events-none absolute bottom-0 right-0 top-0 z-0 hidden w-1/2 min-w-[580px] select-none lg:block xl:min-w-[700px] 2xl:min-w-[800px]"
          aria-hidden="true"
        >
        <div className="relative h-full w-full">
              <Image
                src="/hero-villa-fade.png"
                alt="Luxury contemporary modern villa at sunset"
                fill
                priority
                sizes="(min-width: 1024px) 50vw, 100vw"
                className="object-cover object-left-bottom"
              />
            </div>
          </div>

          <div className="relative z-10 mx-auto max-w-[1440px] px-5 sm:px-8 lg:px-12">
            <div className="max-w-2xl lg:max-w-[620px] xl:max-w-[680px]">
              {/* Main Headline */}
              <h1
                id="hero-heading"
                className="font-display text-5xl font-semibold tracking-tight text-[#0f172a] sm:text-6xl md:text-7xl lg:text-[76px] lg:leading-[1.08]"
              >
                Find. Verify. Invest.
              </h1>

                    {/* Supporting Text */}
          <p className="mt-5 text-lg font-normal leading-relaxed text-[#475569] sm:mt-6 sm:text-xl md:text-[22px] md:leading-snug">
                    Discover verified properties across Nigeria with complete transparency.
                  </p>

                  {/* Search Bar Form */}
                  <form
                    onSubmit={handleSearch}
                    role="search"
                    aria-label="Search properties across Nigeria"
                    className="mt-8 flex w-full items-center rounded-full border border-white/80 bg-white/95 p-2 shadow-[0_12px_36px_rgba(15,23,42,0.08)] backdrop-blur-md transition-shadow focus-within:shadow-[0_14px_44px_rgba(225,193,110,0.18)] sm:mt-10 sm:p-2.5"
                  >
                    {/* Search Icon on left */}
                    <div className="pl-3.5 pr-2 text-[#94a3b8] sm:pl-4">
                      <svg className="h-5 w-5 sm:h-6 sm:w-6" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.2} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
                      </svg>
                    </div>

                    {/* Input Field */}
                    <input
                      type="text"
                      name="q"
                      value={searchQuery}
                      onChange={(e) => setSearchQuery(e.target.value)}
                      placeholder="Search by location, property type..."
                      className="min-h-11 w-full min-w-0 border-0 bg-transparent px-2 text-base text-[#0f172a] placeholder:text-[#94a3b8] focus:outline-none sm:text-lg"
                    />

                    {/* Gold Search Button */}
                    <button
                      type="submit"
                      aria-label="Submit property search"
                      className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-[#E1C16E] text-[#0f172a] shadow-[0_2px_10px_rgba(225,193,110,0.4)] transition-all hover:bg-[#d6b45e] hover:shadow-[0_4px_16px_rgba(225,193,110,0.5)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0b1f26] active:scale-95 sm:h-13 sm:w-13"
                    >
              <svg className="h-5 w-5 sm:h-6 sm:w-6" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.4} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
                    </svg>
                  </button>
                </form>

                {/* Quick Filter Chips matching reference */}
                <div className="mt-5 flex flex-wrap items-center gap-2.5 sm:mt-6 sm:gap-3">
                  {/* Lagos Chip */}
                  <Link
                    href="/properties?q=Lagos"
                    className="inline-flex items-center gap-1.5 rounded-full border border-white/80 bg-white/90 px-4 py-2 text-sm font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.04)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] hover:shadow-[0_4px_14px_rgba(15,23,42,0.08)] active:scale-95"
                  >
                  <svg className="h-4 w-4 text-[#64748b]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
                  </svg>
                  <span>Lagos</span>
                </Link>

                {/* Abuja Chip */}
                <Link
                  href="/properties?q=Abuja"
                  className="inline-flex items-center gap-1.5 rounded-full border border-white/80 bg-white/90 px-4 py-2 text-sm font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.04)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] hover:shadow-[0_4px_14px_rgba(15,23,42,0.08)] active:scale-95"
                >
                  <svg className="h-4 w-4 text-[#64748b]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
                  </svg>
                  <span>Abuja</span>
                </Link>

                {/* Properties Chip */}
                <Link
                  href="/properties"
                  className="inline-flex items-center gap-1.5 rounded-full border border-white/80 bg-white/90 px-4 py-2 text-sm font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.04)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] hover:shadow-[0_4px_14px_rgba(15,23,42,0.08)] active:scale-95"
                >
                  <svg className="h-4 w-4 text-[#64748b]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6" />
                  </svg>
                  <span>Properties</span>
                </Link>

                {/* Auctions Chip */}
                <Link
                  href="/properties?tab=auctions"
                  className="inline-flex items-center gap-1.5 rounded-full border border-white/80 bg-white/90 px-4 py-2 text-sm font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.04)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] hover:shadow-[0_4px_14px_rgba(15,23,42,0.08)] active:scale-95"
                >
                  <svg className="h-4 w-4 text-[#64748b]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10" />
                  </svg>
                  <span>Auctions</span>
                </Link>
              </div>
            </div>

          {/* Mobile View Villa Banner */}
          <div className="mt-10 overflow-hidden rounded-3xl border border-white/60 bg-white shadow-xl lg:hidden">
            <div className="relative aspect-[16/10] w-full">
              <Image
                src="/hero-villa.png"
                alt="Luxury contemporary modern villa at sunset"
                fill
                sizes="(max-width: 1024px) 100vw, 600px"
                className="object-cover"
              />
            </div>
          </div>
        </div>
      </section>
      );
}
