export default function AgentListingLoading() {
  return (
    <main aria-busy="true" className="min-h-screen bg-[#f7f5ef] px-5 py-10 text-[#0b1f26] sm:px-8 sm:py-14">
      <div className="mx-auto max-w-4xl animate-pulse">
        <div className="h-4 w-28 rounded bg-[#e5e0d6]" />
        <div className="mt-8 h-10 w-3/4 rounded bg-[#e5e0d6]" />
        <div className="mt-3 h-5 w-2/3 rounded bg-[#e5e0d6]" />
        <div className="mt-8 space-y-5 rounded-2xl border border-[#e4dfd5] bg-white p-6 sm:p-8">
          <div className="h-5 w-36 rounded bg-[#eeece6]" />
          <div className="grid gap-5 sm:grid-cols-2">{[0, 1, 2, 3].map((item) => <div key={item}><div className="h-4 w-28 rounded bg-[#eeece6]" /><div className="mt-2 h-12 rounded-xl bg-[#f3f1eb]" /></div>)}</div>
        </div>
        <span className="sr-only">Loading listing form</span>
      </div>
    </main>
  );
}
