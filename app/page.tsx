import Image from "next/image";
import Link from "next/link";
import Hero from "@/app/components/home/Hero";
import PropertyCard from "@/app/components/properties/PropertyCard";
import { getPublishedProperties } from "@/lib/data/properties";
import agentPhoto from "@/assets/images/agent/agent_cover.jpg";

const discoveryLinks = [
  { label: "All properties", href: "/properties" },
  { label: "For sale", href: "/properties?type=SALE" },
  { label: "For rent", href: "/properties?type=RENT" },
];

export default async function Home() {
  const properties = await getPublishedProperties({ limit: 6 });

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <Hero />
      <section aria-label="Quick property filters" className="mt-8 border-y border-[#ebe7df] bg-white">
        <nav className="mx-auto flex max-w-7xl flex-wrap gap-2 px-5 py-4 sm:px-8 lg:px-10" aria-label="Property listing type">
          {discoveryLinks.map((item, index) => (
            <Link key={item.href} href={item.href} className={`inline-flex min-h-10 items-center rounded-full border px-5 text-sm font-medium transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] ${
              index === 0 ? "border-[#ecc557] bg-[#ecc557] text-[#17272c] hover:bg-[#f2d576]" : "border-[#ddd8ce] bg-white text-[#263c42] hover:border-[#b99a4a] hover:bg-[#faf7ef]"
            }`}>{item.label}</Link>
          ))}
        </nav>
      </section>

      <section aria-labelledby="recent-properties-heading" className="mx-auto max-w-7xl px-5 py-12 sm:px-8 sm:py-16 lg:px-10 lg:py-20">
        <div className="flex flex-wrap items-end justify-between gap-4">
          <div><p className="text-xs font-semibold uppercase tracking-[0.17em] text-[#806316]">Start exploring</p><h2 id="recent-properties-heading" className="mt-2 font-display text-3xl font-semibold sm:text-4xl">Published properties</h2></div>
          <Link href="/properties" className="inline-flex min-h-10 items-center font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">View all properties</Link>
        </div>

        {properties.length > 0 ? (
          <div className="mt-7 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">{properties.map((property) => <PropertyCard key={property.id} property={property} />)}</div>
        ) : (
          <div className="mt-7 rounded-2xl border border-dashed border-[#d6d0c4] bg-white/75 px-6 py-12 text-center sm:px-10">
            <h3 className="font-display text-2xl font-semibold">No published properties yet</h3>
            <p className="mx-auto mt-3 max-w-lg text-sm leading-6 text-[#58676a]">There are no published listings available right now. Check back soon or browse the discovery page.</p>
            <Link href="/properties" className="mt-6 inline-flex min-h-11 items-center rounded-full bg-[#0b1f26] px-5 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
          </div>
        )}
      </section>

      <section aria-labelledby="agent-intro-heading" className="border-y border-[#e7e2d8] bg-white">
        <div className="mx-auto grid max-w-7xl items-center gap-8 px-5 py-10 sm:px-8 sm:py-14 md:grid-cols-[minmax(0,1fr)_minmax(15rem,0.8fr)] lg:px-10 lg:py-16">
          <div className="max-w-2xl">
            <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">For property professionals</p>
            <h2 id="agent-intro-heading" className="mt-2 font-display text-3xl font-semibold sm:text-4xl">Are you a real estate agent?</h2>
            <p className="mt-3 max-w-xl text-sm leading-6 text-[#58676a] sm:text-base sm:leading-7">Propvault brings published property listings and their available details together. Create an account to explore the platform.</p>
            <Link href="/auth/signup" className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#ecc557] px-5 text-sm font-semibold text-[#17272c] transition-colors hover:bg-[#f2d576] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Create an account</Link>
          </div>
          <div className="relative min-h-56 overflow-hidden rounded-2xl bg-[#ece9e1] sm:min-h-64">
            <Image src={agentPhoto} alt="A property professional showing a home to prospective buyers" sizes="(max-width: 768px) 100vw, 40vw" className="absolute inset-0 h-full w-full object-cover object-center" />
          </div>
        </div>
      </section>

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
    </main>
  );
}
