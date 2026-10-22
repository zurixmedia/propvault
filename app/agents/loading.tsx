export default function AgentsLoading() {
  return (
    <main aria-busy="true" aria-label="Loading agent directory" className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <div className="mx-auto max-w-7xl px-5 pb-8 pt-12 sm:px-8 sm:pb-10 sm:pt-16 lg:px-10 lg:pt-20">
        <div className="animate-pulse border-b border-[#e7e2d8] pb-7">
          <div className="h-3 w-56 rounded bg-[#e5e1d8]" />
          <div className="mt-4 h-10 max-w-xl rounded bg-[#e5e1d8]" />
          <div className="mt-4 h-4 max-w-lg rounded bg-[#e5e1d8]" />
        </div>
        <div className="mt-8 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
          {[0, 1, 2].map((item) => (
            <div key={item} className="overflow-hidden rounded-2xl border border-[#e4dfd5] bg-white">
              <div className="aspect-[16/9] animate-pulse bg-[#e9ede6]" />
              <div className="space-y-3 p-5">
                <div className="h-3 w-32 animate-pulse rounded bg-[#e5e1d8]" />
                <div className="h-7 w-48 max-w-full animate-pulse rounded bg-[#e5e1d8]" />
              </div>
            </div>
          ))}
        </div>
      </div>
    </main>
  );
}
