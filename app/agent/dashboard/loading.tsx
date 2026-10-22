export default function AgentDashboardLoading() {
  return (
    <main aria-busy="true" aria-live="polite" className="min-h-screen bg-[#f7f5ef] px-5 py-10 text-[#0b1f26] sm:px-8 sm:py-14">
      <div className="mx-auto max-w-7xl">
        <span className="sr-only">Loading agent dashboard</span>
        <div className="h-3 w-40 animate-pulse rounded bg-[#ded9ce]" />
        <div className="mt-4 h-11 max-w-xl animate-pulse rounded bg-[#e9e5dc]" />
        <div className="mt-8 grid grid-cols-2 gap-3 lg:grid-cols-4">
          {[0, 1, 2, 3].map((item) => <div key={item} className="h-28 animate-pulse rounded-2xl border border-[#e4dfd5] bg-white" />)}
        </div>
        <div className="mt-8 space-y-4">
          {[0, 1, 2].map((item) => <div key={item} className="h-36 animate-pulse rounded-2xl border border-[#e4dfd5] bg-white" />)}
        </div>
      </div>
    </main>
  );
}
