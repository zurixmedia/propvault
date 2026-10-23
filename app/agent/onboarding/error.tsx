"use client";

export default function AgentOnboardingError({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <main className="min-h-[65vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <section className="mx-auto max-w-2xl rounded-2xl border border-[#e4dfd5] bg-white p-8 text-center sm:p-12">
        <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent onboarding</p>
        <h1 className="mt-3 font-display text-3xl font-semibold text-[#172f35]">We couldn&apos;t load your profile status.</h1>
        <p className="mt-3 text-sm leading-6 text-[#58676a]">Your saved profile and verification status were not changed. Try again in a moment.</p>
        <button type="button" onClick={reset} className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Try again</button>
      </section>
    </main>
  );
}
