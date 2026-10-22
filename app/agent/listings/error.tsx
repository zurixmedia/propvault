"use client";

import Link from "next/link";
import { useEffect } from "react";
import Footer from "@/app/components/layout/Footer";

export default function AgentListingError({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    console.error("Agent listing page failed to load:", error);
  }, [error]);

  return (
    <main className="flex min-h-[65vh] flex-col bg-[#f7f5ef] text-[#0b1f26]">
      <section className="mx-auto flex w-full max-w-3xl flex-1 items-center px-5 py-12 sm:px-8">
        <div className="w-full rounded-2xl border border-[#e4dfd5] bg-white px-6 py-10 text-center shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:px-12 sm:py-12">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace</p>
          <h1 className="mt-3 font-display text-3xl font-semibold text-[#172f35] sm:text-4xl">Listing could not be loaded</h1>
          <p className="mx-auto mt-4 max-w-lg text-sm leading-6 text-[#58676a]">We couldn’t retrieve the listing details. Your saved information has not been changed.</p>
          <div className="mt-7 flex flex-wrap justify-center gap-3">
            <button type="button" onClick={() => reset()} className="inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Try again</button>
            <Link href="/agent/dashboard" className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4ca] px-5 text-sm font-semibold text-[#365c49] transition-colors hover:bg-[#f4f6f1] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Dashboard</Link>
          </div>
        </div>
      </section>
      <Footer />
    </main>
  );
}
