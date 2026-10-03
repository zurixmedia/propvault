import Link from "next/link";

export default function Navbar() {
  return (
    <header className="border-b border-white/10 bg-[var(--pv-navy)]">
      <nav className="mx-auto flex max-w-7xl items-center justify-between px-6 py-5">
        <Link href="/" className="font-display text-2xl font-bold">
          Propvault
        </Link>

        <div className="flex items-center gap-8">
          <Link
            href="/properties"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            Properties
          </Link>

          <Link
            href="/agents"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            Agents
          </Link>

          <Link
            href="/how-it-works"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            How It Works
          </Link>
        </div>
      </nav>
    </header>
  );
}
