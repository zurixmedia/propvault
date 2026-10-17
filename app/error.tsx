"use client";

import { useEffect } from "react";

export default function AppError({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error("Page rendering error:", error.digest || "Unexpected error");
  }, [error]);

  return (
    <main className="min-h-[60vh] bg-[#f7f5ef] px-5 py-16 text-[#0b1f26] sm:px-8">
      <div className="mx-auto max-w-2xl rounded-2xl border border-[#e6e1d7] bg-white px-6 py-12 text-center shadow-sm sm:px-12">
        <h1 className="font-display text-3xl font-semibold">
          This page could not be loaded
        </h1>
        <p className="mx-auto mt-3 max-w-md text-sm leading-6 text-[#58676a]">
          Something went wrong while loading Propvault. Please try again.
        </p>
        <button
          type="button"
          onClick={() => reset()}
          className="mt-6 min-h-11 rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44]"
        >
          Try again
        </button>
      </div>
    </main>
  );
}
