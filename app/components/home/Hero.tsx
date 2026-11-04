"use client";

import Image from "next/image";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState, type FormEvent } from "react";
import sunsetVilla from "@/assets/images/house/Sunset Cliffside Villa by the Sea.png";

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
      className="relative -mt-20 min-h-[600px] w-full overflow-hidden pb-10 pt-24 sm:min-h-[680px] sm:pb-24 sm:pt-40 lg:min-h-[720px] lg:pb-32 lg:pt-44"
    >
      {/* Full Hero Background Image — no fade or blur overlays */}
      <Image
        src={sunsetVilla}
        alt="Sunset cliffside villa by the sea"
        fill
        priority
        sizes="100vw"
        className="object-cover object-center"
        style={{ zIndex: 0 }}
      />

      <div className="relative z-10 mx-auto max-w-[1440px] px-5 pt-7 sm:px-8 sm:pt-0 lg:px-12">
        <div className="max-w-2xl lg:max-w-[620px] xl:max-w-[680px]">
          {/* Main Headline — keep size as-is */}
          <h1
            id="hero-heading"
            className="font-display text-5xl font-semibold tracking-tight text-[#0b1f26] drop-shadow-[0_2px_10px_rgba(255,255,255,0.35)] sm:text-6xl md:text-7xl lg:text-[76px] lg:leading-[1.08]"
          >
            Find your dream property...
          </h1>

          {/* Supporting Text — smaller on mobile with 22px spacing */}
          <p className="mt-[22px] text-sm font-medium leading-snug text-[#1e293b] drop-shadow-[0_1px_6px_rgba(255,255,255,0.35)] sm:mt-6 sm:text-xl sm:leading-relaxed md:text-[22px] md:leading-snug">
            Discover verified properties across Nigeria with complete transparency.
          </p>

          {/* Search Bar Form — smaller on mobile with 22px spacing */}
          <form
            onSubmit={handleSearch}
            role="search"
            aria-label="Search properties across Nigeria"
            className="mt-[22px] flex w-full items-center rounded-full border border-white/90 bg-white/95 p-1 shadow-[0_12px_36px_rgba(15,23,42,0.18)] backdrop-blur-md transition-shadow focus-within:shadow-[0_14px_44px_rgba(225,193,110,0.35)] sm:mt-10 sm:p-2.5"
          >
                  {/* Search Icon */}
                  <div className="pl-3 pr-1.5 text-[#94a3b8] sm:pl-4">
                    <svg className="h-4 w-4 sm:h-6 sm:w-6" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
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
                    className="min-h-9 w-full min-w-0 border-0 bg-transparent px-1.5 text-sm text-[#0f172a] placeholder:text-[#94a3b8] focus:outline-none sm:min-h-11 sm:px-2 sm:text-lg"
                  />

                  {/* Gold Search Button */}
                  <button
                    type="submit"
                    aria-label="Submit property search"
                    className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-[#E1C16E] text-[#0f172a] shadow-[0_2px_10px_rgba(225,193,110,0.4)] transition-all hover:bg-[#d6b45e] hover:shadow-[0_4px_16px_rgba(225,193,110,0.5)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0b1f26] active:scale-95 sm:h-12 sm:w-12"
                  >
                      <svg className="h-4 w-4 sm:h-5 sm:w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.4} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
                      </svg>
                  </button>
                </form>

          {/* Quick Filter Chips — smaller on mobile with 22px spacing */}
          <div className="mt-[22px] flex flex-wrap items-center gap-1.5 sm:mt-6 sm:gap-3">
                    {/* Lagos */}
                    <Link
                      href="/properties?q=Lagos"
                      className="inline-flex items-center gap-1 rounded-full border border-white/90 bg-white/95 px-3 py-1 text-xs font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.1)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] active:scale-95 sm:gap-1.5 sm:px-4 sm:py-2 sm:text-sm"
                    >
                        <svg className="h-3 w-3 text-[#64748b] sm:h-4 sm:w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
                        </svg>
                        <span>Lagos</span>
                    </Link>

                    {/* Abuja */}
                    <Link
                      href="/properties?q=Abuja"
                      className="inline-flex items-center gap-1 rounded-full border border-white/90 bg-white/95 px-3 py-1 text-xs font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.1)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] active:scale-95 sm:gap-1.5 sm:px-4 sm:py-2 sm:text-sm"
                    >
                        <svg className="h-3 w-3 text-[#64748b] sm:h-4 sm:w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z" />
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 11a3 3 0 11-6 0 3 3 0 016 0z" />
                        </svg>
                        <span>Abuja</span>
                    </Link>

                    {/* Properties */}
                    <Link
                      href="/properties"
                      className="inline-flex items-center gap-1 rounded-full border border-white/90 bg-white/95 px-3 py-1 text-xs font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.1)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] active:scale-95 sm:gap-1.5 sm:px-4 sm:py-2 sm:text-sm"
                    >
                        <svg className="h-3 w-3 text-[#64748b] sm:h-4 sm:w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6" />
                        </svg>
                        <span>Properties</span>
                    </Link>

                    {/* Auctions */}
                    <Link
                      href="/properties?tab=auctions"
                      className="inline-flex items-center gap-1 rounded-full border border-white/90 bg-white/95 px-3 py-1 text-xs font-medium text-[#334155] shadow-[0_2px_10px_rgba(15,23,42,0.1)] backdrop-blur-sm transition-all hover:border-[#E1C16E] hover:bg-white hover:text-[#0f172a] active:scale-95 sm:gap-1.5 sm:px-4 sm:py-2 sm:text-sm"
                    >
                        <svg className="h-3 w-3 text-[#64748b] sm:h-4 sm:w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10" />
                        </svg>
                        <span>Auctions</span>
                    </Link>
                  </div>
                </div>
              </div>
            </section>
            );
}
