export default function PropertyDetailLoading() {
  return (
    <main aria-busy="true" aria-live="polite" className="min-h-screen bg-[#f7f5ef] px-5 py-10 text-[#0b1f26] sm:px-8 sm:py-14">
      <div className="mx-auto max-w-7xl">
        <span className="sr-only">Loading property details</span>
        <div className="h-4 w-40 animate-pulse rounded bg-[#ded9ce]" />
        <div className="mt-8 h-12 max-w-2xl animate-pulse rounded bg-[#e9e5dc]" />
        <div className="mt-4 h-5 max-w-md animate-pulse rounded bg-[#e9e5dc]" />
        <div className="mt-8 grid gap-4 lg:grid-cols-[minmax(0,1fr)_18rem]">
          <div className="space-y-5">
            {[0, 1, 2, 3].map((item) => (
              <div key={item} className="h-48 animate-pulse rounded-2xl border border-[#e6e1d7] bg-white" />
            ))}
          </div>
          <div className="h-56 animate-pulse rounded-2xl border border-[#e6e1d7] bg-white" />
        </div>
      </div>
    </main>
  );
}
