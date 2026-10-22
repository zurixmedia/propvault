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

      <form action="/properties" method="get" role="search" aria-label="Search properties" className="relative z-10 mx-auto -mt-5 grid max-w-5xl gap-3 rounded-2xl border border-[#e8e3d9] bg-white p-4 shadow-[0_14px_38px_rgba(11,31,38,0.12)] sm:-mt-7 sm:grid-cols-[minmax(0,1fr)_minmax(10rem,0.55fr)_auto] sm:items-end sm:rounded-full sm:px-6 sm:py-4">
        <div className="min-w-0">
          <label htmlFor="home-city" className="mb-1.5 block text-xs font-semibold text-[#263c42]">City</label>
          <input id="home-city" name="q" type="search" maxLength={100} placeholder="Search destinations" className="min-h-10 w-full min-w-0 rounded-lg border-0 bg-transparent px-0 text-sm text-[#0b1f26] placeholder:text-[#788487] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]" />
        </div>
        <div className="min-w-0 border-t border-[#eeeae2] pt-2 sm:border-l sm:border-t-0 sm:pl-5 sm:pt-0">
          <label htmlFor="home-listing-type" className="mb-1.5 block text-xs font-semibold text-[#263c42]">Listing type</label>
          <select id="home-listing-type" name="type" defaultValue="" className="min-h-10 w-full rounded-lg border-0 bg-transparent px-0 text-sm text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">
            <option value="">For sale or rent</option><option value="SALE">For sale</option><option value="RENT">For rent</option>
          </select>
        </div>
        <button type="submit" className="min-h-11 rounded-full bg-[#eca13b] px-6 text-sm font-semibold text-[#17272c] transition-colors hover:bg-[#f2b457] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] sm:min-w-28">Search</button>
      </form>
    </section>
  );
}
