"use client";

import { useEffect } from "react";

type ErrorProps = {
  error: Error & { digest?: string };
  reset: () => void;
  retry?: () => void;
};

export default function PropertiesError({ error, reset, retry }: ErrorProps) {
  useEffect(() => {
    // Avoid logging credentials or private details. Only log digest or generic notification.
    console.error("Properties retrieval error:", error.digest || "An unexpected error occurred.");
  }, [error]);

  const handleRetry = retry || reset;

  return (
    <main className="min-h-screen px-6 py-16">
      <div className="mx-auto max-w-7xl">
        <h1 className="font-display text-5xl">Properties</h1>
        <p className="mt-4 text-white/70">Browse disclosed properties.</p>

        <div className="mt-12 rounded-xl border border-red-500/20 bg-red-950/20 p-8 text-center sm:p-12">
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-red-500/10 text-red-400">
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
                strokeWidth={2}
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
              />
            </svg>
          </div>

          <h2 className="mt-4 font-display text-2xl font-semibold text-[var(--pv-cream)]">
            Unable to Load Properties
          </h2>

          <p className="mx-auto mt-2 max-w-md text-sm text-white/70">
            A temporary issue occurred while retrieving published property listings.
            Please try again later.
          </p>

          {handleRetry && (
            <button
              type="button"
              onClick={() => handleRetry()}
              className="mt-6 rounded-md bg-[var(--pv-gold)] px-5 py-2.5 text-sm font-medium text-[var(--pv-navy)] transition-opacity hover:opacity-90"
            >
              Try Again
            </button>
          )}
        </div>
      </div>
    </main>
  );
}
