"use client";

export default function AgentDashboardError({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <main className="min-h-[60vh] bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div role="alert" className="mx-auto max-w-3xl rounded-2xl border border-[#e4dfd5] bg-white px-6 py-12 text-center shadow-[0_8px_24px_rgba(11,31,38,0.04)] sm:px-12">
        <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace</p>
        <h1 className="mt-2 font-display text-3xl font-semibold text-[#172f35]">Dashboard could not be loaded</h1>
        <p className="mx-auto mt-3 max-w-md text-sm leading-6 text-[#58676a]">A temporary issue occurred while retrieving your authorized listing information. Please try again.</p>
        <button type="button" onClick={reset} className="mt-6 min-h-11 rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Try again</button>
      </div>
    </main>
  );
}
