import link from "next/link";

export default function Navbar() {
  return (
    <header className="border-b border-white/10 bg-[var(--pv-navy)]">
      <nav className="mx-auto flex max-w-7xl items-center justify-between px-6 py-5">
        <link href="/" className="font-display text-2xl font-bold">
          Propvault
        </link>

        <div className="classname">
          <link
            href="/properties"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            Properties
          </link>

          <link
            href="/agents"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            Agents
          </link>

          <link
            href="/how-it-works"
            className="text-sm text-[var(--pv-cream)] transition-opacity hover:opacity-70"
          >
            How It Works
          </link>
        </div>
      </nav>
    </header>
  );
}
