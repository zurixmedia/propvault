import Image from "next/image";
import Link from "next/link";
import heroImage from "@/assets/images/house/Sunset Cliffside Villa by the Sea.png";

export default function Hero() {
  return (
    <section aria-labelledby="home-heading" className="mx-auto max-w-[1480px] px-4 pt-5 sm:px-6 sm:pt-7 lg:px-10">
      <div className="relative isolate flex min-h-[390px] overflow-hidden rounded-[1.75rem] bg-[#26383c] sm:min-h-[440px] lg:min-h-[500px]">
        <Image src={heroImage} alt="A modern home beside the sea at sunset" priority sizes="(max-width: 640px) 100vw, (max-width: 1024px) 100vw, 1480px" className="absolute inset-0 -z-20 h-full w-full object-cover object-center" />
        <div className="absolute inset-0 -z-10 bg-gradient-to-r from-[#10232d]/85 via-[#10232d]/45 to-transparent" />
        <div className="flex w-full flex-col items-start justify-center px-6 py-10 text-white sm:px-10 lg:px-16">
          <p className="text-xs font-semibold uppercase tracking-[0.2em] text-[#f0cd68]">A clearer way to find home</p>
          <h1 id="home-heading" className="mt-4 max-w-2xl font-display text-4xl font-semibold leading-[1.06] tracking-tight sm:text-5xl lg:text-7xl">Find your perfect property.</h1>
          <p className="mt-4 max-w-xl text-sm leading-6 text-white/90 sm:text-base sm:leading-7">Explore published homes and compare the details that matter for your next move.</p>
          <Link href="/properties" className="mt-7 inline-flex min-h-11 items-center rounded-full bg-[#0b1f26] px-6 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#f0cd68]">Explore properties</Link>
        </div>
      </div>

      <form
        action="/properties"
        method="get"
        role="search"
        aria-label="Search properties"
        className="relative z-10 mx-auto mt-4 w-full max-w-xl rounded-2xl border border-[#e8e3d9] bg-white p-3 shadow-[0_12px_32px_rgba(11,31,38,0.08)] sm:mt-5 sm:p-4 md:max-w-2xl lg:-mt-9 lg:grid lg:max-w-[840px] lg:grid-cols-[minmax(0,1.2fr)_auto_minmax(0,1fr)_auto] lg:items-center lg:gap-0 lg:rounded-full lg:p-2 lg:pl-6 lg:shadow-[0_18px_48px_rgba(11,31,38,0.14)]"
      >
        <div className="min-w-0 px-2 py-1.5 sm:px-3 sm:py-2 lg:py-1 lg:pl-0 lg:pr-4">
          <label htmlFor="home-city" className="mb-0.5 block text-xs font-semibold text-[#263c42]">
            City
          </label>
          <input
            id="home-city"
            name="q"
            type="search"
            maxLength={100}
            placeholder="Search destinations"
            className="min-h-9 w-full min-w-0 rounded-lg border-0 bg-transparent px-0 text-[15px] text-[#0b1f26] placeholder:text-[#788487] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
          />
        </div>

        <div className="hidden h-9 w-px bg-[#eeeae2] lg:block" aria-hidden="true" />

        <div className="min-w-0 border-t border-[#eeeae2] px-2 py-1.5 sm:px-3 sm:py-2 lg:border-t-0 lg:py-1 lg:pl-5 lg:pr-3">
          <label htmlFor="home-listing-type" className="mb-0.5 block text-xs font-semibold text-[#263c42]">
            Listing type
          </label>
          <div className="relative">
            <select
              id="home-listing-type"
              name="type"
              defaultValue=""
              className="min-h-9 w-full appearance-none rounded-lg border-0 bg-transparent pr-7 text-[15px] text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            >
              <option value="">For sale or rent</option>
              <option value="SALE">For sale</option>
              <option value="RENT">For rent</option>
            </select>
            <svg
              className="pointer-events-none absolute right-1.5 top-1/2 h-4 w-4 -translate-y-1/2 text-[#58676a]"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
              aria-hidden="true"
            >
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 9l-7 7-7-7" />
            </svg>
          </div>
        </div>

        <button
          type="submit"
          className="mt-2 inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-full bg-[#eca13b] px-6 text-sm font-semibold text-[#17272c] transition-[background-color,transform] hover:-translate-y-0.5 hover:bg-[#f2b457] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] active:translate-y-0 lg:mt-0 lg:min-w-28 lg:w-auto"
        >
          <svg className="h-4 w-4 text-[#17272c]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.2} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
          </svg>
          Search
        </button>
      </form>
    </section>
  );
}
