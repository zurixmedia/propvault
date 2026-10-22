"use client";

import Link from "next/link";
import Footer from "@/app/components/layout/Footer";

export default function AgentDashboardError({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <>
      <main className="grid min-h-[calc(100svh-5rem)] place-items-center bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
        <div className="mx-auto grid w-full max-w-6xl gap-8 lg:grid-cols-[0.9fr_1.1fr] lg:items-center lg:gap-16">
          <div className="max-w-xl">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[#806316]">Propvault · agent workspace</p>
            <h1 className="mt-4 font-display text-4xl font-medium leading-tight tracking-tight text-[#172f35] sm:text-5xl">Your workspace needs a moment.</h1>
            <p className="mt-5 max-w-lg text-sm leading-7 text-[#58676a] sm:text-base">
              We couldn’t retrieve your authorized listing information. Your listings haven’t been changed. Try loading the dashboard again, or return to your account.
            </p>
          </div>

          <section aria-label="Dashboard recovery" className="relative overflow-hidden rounded-[1.75rem] border border-[#e4dfd5] bg-white p-6 shadow-[0_16px_48px_rgba(11,31,38,0.06)] sm:p-9">
            <div aria-hidden="true" className="absolute -right-12 -top-12 h-40 w-40 rounded-full border border-[#e7e2d8]" />
            <div className="relative">
              <span aria-hidden="true" className="inline-flex h-11 w-11 items-center justify-center rounded-full bg-[#f5eedb] text-lg text-[#806316]">↻</span>
              <h2 className="mt-5 font-display text-2xl font-semibold text-[#203c32]">Let’s get you back in</h2>
              <p className="mt-2 text-sm leading-6 text-[#69777a]">A fresh request will check your session and listing access again.</p>
              <div className="mt-7 flex flex-wrap gap-3">
                <button type="button" onClick={reset} className="inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Try again</button>
                <Link href="/account" className="inline-flex min-h-11 items-center rounded-lg border border-[#d8d4ca] px-5 text-sm font-semibold text-[#365c49] transition-colors hover:bg-[#f4f6f1] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Return to account</Link>
              </div>
              <div className="mt-7 border-t border-[#ece8df] pt-5">
                <Link href="/properties" className="text-sm font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">Browse published properties</Link>
              </div>
            </div>
          </section>
        </div>
      </main>
      <Footer />
    </>
  );
}
