import Link from "next/link";

export default function Footer() {
  return (
    <footer className="bg-[#f0eee8]">
      <div className="mx-auto flex max-w-7xl flex-col gap-5 px-5 py-7 sm:flex-row sm:items-center sm:justify-between sm:px-8 lg:px-10">
        <Link href="/" className="font-display text-xl font-semibold tracking-tight text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">Propvault</Link>
        <nav aria-label="Footer navigation" className="flex flex-wrap gap-x-5 gap-y-2 text-sm text-[#46585c]">
          <Link href="/properties" className="hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Properties</Link>
          <Link href="/how-it-works" className="hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">How it works</Link>
          <Link href="/account" className="hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">My account</Link>
        </nav>
      </div>
    </footer>
  );
}
