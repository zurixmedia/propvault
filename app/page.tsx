export default function Home() {
  return (
    <main className="min-h-screen px-8 py-16">
      <p className="font-data text-sm uppercase tracking-widest">
        PROPVAULT / DESIGN SYSTEM
      </p>

      <h1 className="font-display mt-6 text-6xl">
        Property information,
        <br />
        made transparent.
      </h1>

      <p className="mt-6 max-w-xl text-lg">
        A property platform built around disclosure, verification and informed
        decisions.
      </p>

      <div className="mt-12 flex gap-4">
        <div className="rounded-lg bg-[var(--pv-gold)] px-5 py-3 text-black">
          Gold Accent
        </div>

        <div className="rounded-lg bg-[var(--pv-green)] px-5 py-3">
          Verified
        </div>

        <div className="rounded-lg bg-[var(--pv-amber)] px-5 py-3 text-black">
          Review
        </div>

        <div className="rounded-lg bg-[var(--pv-red)] px-5 py-3">Issue</div>
      </div>
    </main>
  );
}
