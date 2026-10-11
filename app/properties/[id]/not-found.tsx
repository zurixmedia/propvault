import Link from "next/link";

export default function PropertyNotFound() {
  return (
    <main className="min-h-screen px-6 py-16">
      <div className="mx-auto max-w-4xl">
        <Link
          href="/properties"
          className="inline-flex items-center gap-2 text-sm text-white/60 transition-colors hover:text-white"
        >
          <svg
            className="h-4 w-4"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
            aria-hidden="true"
          >
            <path
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={2}
              d="M10 19l-7-7m0 0l7-7m-7 7h18"
            />
          </svg>
          Back to Properties
        </Link>

        <div className="mt-12 rounded-xl border border-white/10 bg-white/[0.02] p-12 text-center">
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full border border-white/10 bg-white/5 text-white/50">
            <svg
              className="h-6 w-6"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
              aria-hidden="true"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={1.5}
                d="M9.172 16.172a4 4 0 015.656 0M9 10h.01M15 10h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>

          <h1 className="mt-4 font-display text-3xl font-semibold text-[var(--pv-cream)]">
            Property Not Found
          </h1>

          <p className="mx-auto mt-2 max-w-md text-sm text-white/70">
            The property you are looking for does not exist, has been archived, or is
            not publicly disclosed.
          </p>

          <div className="mt-8">
            <Link
              href="/properties"
              className="inline-block rounded-md bg-[var(--pv-gold)] px-5 py-2.5 text-sm font-medium text-[var(--pv-navy)] transition-opacity hover:opacity-90"
            >
              Browse Available Properties
            </Link>
          </div>
        </div>
      </div>
    </main>
  );
}
