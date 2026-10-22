import Link from "next/link";
import Footer from "@/app/components/layout/Footer";

export default function PropertyNotFound() {
  return (
    <main className="min-h-screen bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div className="mx-auto max-w-4xl">
        <Link
          href="/properties"
          className="inline-flex min-h-10 items-center gap-2 text-sm font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
        >
          <span aria-hidden="true">←</span> Back to properties
        </Link>

        <div className="mt-8 rounded-2xl border border-[#e4dfd5] bg-white px-6 py-12 text-center shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:px-12 sm:py-16">
          <div aria-hidden="true" className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-[#f3eee1] text-xl text-[#806316]">
            ?
          </div>
          <h1 className="mt-4 font-display text-3xl font-semibold text-[#172f35]">Property not found</h1>
          <p className="mx-auto mt-3 max-w-md text-sm leading-6 text-[#58676a]">
            This property may not exist, may have been archived, or may not be publicly available.
          </p>
          <Link
            href="/properties"
            className="mt-7 inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
          >
            Browse properties
          </Link>
        </div>
      </div>
      <Footer />
    </main>
  );
}
