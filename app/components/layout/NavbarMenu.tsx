"use client";

import Link from "next/link";
import { useState } from "react";

const linkClass = "inline-flex min-h-11 items-center rounded-lg px-3 text-sm font-medium text-[#344a50] transition-colors hover:bg-[#f0ede5] hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]";
const actionClass = "inline-flex min-h-11 items-center justify-center rounded-lg px-4 text-sm font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]";

export default function NavbarMenu({ signedIn, listingPath }: { signedIn: boolean; listingPath: string }) {
  const [open, setOpen] = useState(false);
  const signInPath = "/auth/login?next=%2Fagent%2Fonboarding";

  function closeMenu() {
    setOpen(false);
  }

  return (
    <>
      <div className="hidden items-center gap-x-7 text-sm font-medium text-[#344a50] lg:flex">
        <Link href="/properties" className="rounded-full border border-[#ddd8ce] px-3 py-1.5 hover:border-[#b99a4a] hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Properties</Link>
        <Link href="/agents" className="rounded-sm hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">Agents</Link>
        <Link href="/how-it-works" className="rounded-sm hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]">How it works</Link>
      </div>

      <div className="hidden items-center gap-2 lg:flex">
        {signedIn ? (
          <>
            <Link href="/account" className={`${actionClass} text-[#344a50] hover:bg-[#f0ede5]`}>My account</Link>
            <Link href={listingPath} className={`${actionClass} bg-[#0b1f26] text-white hover:bg-[#183b44]`}>List a property</Link>
          </>
        ) : (
          <>
            <Link href={signInPath} className={`${actionClass} text-[#344a50] hover:bg-[#f0ede5]`}>Sign in</Link>
            <Link href={listingPath} className={`${actionClass} bg-[#0b1f26] text-white hover:bg-[#183b44]`}>List a property</Link>
          </>
        )}
      </div>

      <button
        type="button"
        className="inline-flex h-11 w-11 items-center justify-center rounded-lg border border-[#ddd8ce] text-[#0b1f26] transition-colors hover:bg-[#f0ede5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] lg:hidden"
        aria-label={open ? "Close navigation menu" : "Open navigation menu"}
        aria-expanded={open}
        aria-controls="mobile-primary-menu"
        onClick={() => setOpen((current) => !current)}
      >
        <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" className="h-6 w-6" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round">
          {open ? <path d="m6 6 12 12M18 6 6 18" /> : <path d="M4 6h16M4 12h16M4 18h16" />}
        </svg>
      </button>

      <div id="mobile-primary-menu" className={`${open ? "grid" : "hidden"} basis-full gap-1 border-t border-[#e6e1d7] pt-3 lg:hidden`}>
        <Link href="/properties" onClick={closeMenu} className={`${linkClass} border border-[#ddd8ce]`}>Properties</Link>
        <Link href="/agents" onClick={closeMenu} className={linkClass}>Agents</Link>
        <Link href="/how-it-works" onClick={closeMenu} className={linkClass}>How it works</Link>
        <div className="mt-2 flex flex-wrap gap-2 border-t border-[#e6e1d7] pt-3">
          {signedIn ? (
            <Link href="/account" onClick={closeMenu} className={`${actionClass} border border-[#ddd8ce] text-[#344a50] hover:bg-[#f0ede5]`}>My account</Link>
          ) : (
            <Link href={signInPath} onClick={closeMenu} className={`${actionClass} border border-[#ddd8ce] text-[#344a50] hover:bg-[#f0ede5]`}>Sign in</Link>
          )}
          <Link href={listingPath} onClick={closeMenu} className={`${actionClass} bg-[#0b1f26] text-white hover:bg-[#183b44]`}>List a property</Link>
        </div>
      </div>
    </>
  );
}
