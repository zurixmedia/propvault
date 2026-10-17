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
    <main className="min-h-screen bg-[#f7f5ef] px-5 py-12 text-[#0b1f26] sm:px-8 sm:py-16">
      <div className="mx-auto max-w-7xl">
        <div className="rounded-2xl border border-[#e6e1d7] bg-white px-6 py-12 text-center shadow-sm sm:px-12">
          <h1 className="font-display text-3xl font-semibold">
            Unable to Load Properties
          </h1>

          <p className="mx-auto mt-3 max-w-md text-sm leading-6 text-[#58676a]">
            A temporary issue occurred while retrieving published property
            listings. Please try again.
          </p>

          {handleRetry && (
            <button
              type="button"
              onClick={() => handleRetry()}
              className="mt-6 min-h-11 rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44]"
            >
              Try Again
            </button>
          )}
        </div>
      </div>
    </main>
  );
}
