export default function LoadingProperties() {
  return (
    <main
      aria-busy="true"
      aria-live="polite"
      className="min-h-[45vh] bg-[#f7f5ef] px-5 py-16 text-[#0b1f26] sm:px-8"
    >
      <div className="mx-auto max-w-7xl">
        <span className="sr-only">Loading property listings</span>
        <div className="h-3 w-32 animate-pulse rounded bg-[#ded9ce]" />
        <div className="mt-4 h-10 max-w-md animate-pulse rounded bg-[#e9e5dc]" />
        <div className="mt-8 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
          {[0, 1, 2].map((item) => (
            <div
              key={item}
              className="overflow-hidden rounded-2xl border border-[#e6e1d7] bg-white"
            >
              <div className="aspect-[16/10] animate-pulse bg-[#ece9e1]" />
              <div className="space-y-3 p-5">
                <div className="h-3 w-1/3 animate-pulse rounded bg-[#e9e5dc]" />
                <div className="h-6 w-3/4 animate-pulse rounded bg-[#e9e5dc]" />
                <div className="h-4 w-1/2 animate-pulse rounded bg-[#e9e5dc]" />
              </div>
            </div>
          ))}
        </div>
      </div>
    </main>
  );
}
