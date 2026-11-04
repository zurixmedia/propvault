"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";

export default function NavbarMenu({
  signedIn,
  listingPath,
}: {
  signedIn: boolean;
  listingPath: string;
}) {
  const [open, setOpen] = useState(false);
  const [propertiesDropdown, setPropertiesDropdown] = useState(false);
  const pathname = usePathname();
  const signInPath = "/auth/login?next=%2Fagent%2Fonboarding";

  function closeMenu() {
    setOpen(false);
    setPropertiesDropdown(false);
  }

  return (
    <>
      {/* Desktop Navigation Links */}
      <div className="hidden items-center gap-7 lg:flex">
        {/* Properties with dropdown indicator */}
        <div
          className="relative"
          onMouseEnter={() => setPropertiesDropdown(true)}
          onMouseLeave={() => setPropertiesDropdown(false)}
        >
          <Link
            href="/properties"
            className={`inline-flex items-center gap-1.5 text-[15px] font-medium transition-colors hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E] ${pathname.startsWith("/properties") ? "font-semibold text-[#0b1f26]" : "text-[#344a50]"
              }`}
          >
            Properties
            <svg
              className={`h-4 w-4 transition-transform ${propertiesDropdown ? "rotate-180" : ""}`}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
              aria-hidden="true"
            >
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="m19 9-7 7-7-7" />
            </svg>
          </Link>

          {/* Properties Dropdown Menu */}
          {propertiesDropdown && (
            <div className="absolute left-0 top-full pt-2">
              <div className="w-48 rounded-2xl border border-[#e8e4db] bg-white p-2 shadow-xl shadow-black/5">
                <Link
                  href="/properties"
                  onClick={() => setPropertiesDropdown(false)}
                  className="block rounded-xl px-3 py-2 text-sm font-medium text-[#263c42] hover:bg-[#faf8f2] hover:text-[#0b1f26]"
                >
                  All Properties
                </Link>
                <Link
                  href="/properties?type=SALE"
                  onClick={() => setPropertiesDropdown(false)}
                  className="block rounded-xl px-3 py-2 text-sm font-medium text-[#263c42] hover:bg-[#faf8f2] hover:text-[#0b1f26]"
                >
                  For Sale
                </Link>
                <Link
                  href="/properties?type=RENT"
                  onClick={() => setPropertiesDropdown(false)}
                  className="block rounded-xl px-3 py-2 text-sm font-medium text-[#263c42] hover:bg-[#faf8f2] hover:text-[#0b1f26]"
                >
                  For Rent
                </Link>
              </div>
            </div>
          )}
        </div>

        {/* Auctions */}
        <Link
          href="/properties?tab=auctions"
          className="text-[15px] font-medium text-[#344a50] transition-colors hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E]"
        >
          Auctions
        </Link>

        {/* About (mapped to how-it-works or about section) */}
        <Link
          href="/how-it-works"
          className="text-[15px] font-medium text-[#344a50] transition-colors hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E]"
        >
          About
        </Link>

        {/* Contact */}
        <Link
          href="/agents"
          className="text-[15px] font-medium text-[#344a50] transition-colors hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E]"
        >
          Contact
        </Link>
      </div>

      {/* Desktop Auth & CTAs matching reference */}
      <div className="hidden items-center gap-3 lg:flex">
        {signedIn ? (
          <Link
            href="/account"
            className="inline-flex min-h-10 items-center justify-center rounded-full px-5 text-sm font-medium text-[#263c42] transition-colors hover:bg-[#f4f2ea] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E]"
          >
            My Account
          </Link>
        ) : (
          <Link
            href={signInPath}
            className="inline-flex min-h-10 items-center justify-center rounded-full border border-[#e4ded4] bg-white px-5 text-sm font-semibold text-[#17272c] transition-colors hover:bg-[#fbf9f4] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E]"
          >
            Sign In
          </Link>
        )}

        {/* Gold List a property button with right-facing arrow */}
        <Link
          href={listingPath}
          className="inline-flex min-h-10 items-center justify-center gap-1.5 rounded-full bg-[#E1C16E] px-5 text-sm font-semibold text-[#17272c] shadow-[0_2px_8px_rgba(225,193,110,0.3)] transition-all hover:bg-[#d6b45e] hover:shadow-[0_4px_12px_rgba(225,193,110,0.4)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0b1f26] active:scale-[0.98]"
        >
          <span>List a property</span>
          <svg className="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.2} d="M9 5l7 7-7 7" />
          </svg>
        </Link>
      </div>

      {/* Mobile Menu Toggle Button */}
      <button
        type="button"
        className="inline-flex h-10 w-10 items-center justify-center rounded-full border border-[#e4ded4] text-[#0b1f26] transition-colors hover:bg-[#f4f2ea] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#E1C16E] lg:hidden"
        aria-label={open ? "Close navigation menu" : "Open navigation menu"}
        aria-expanded={open}
        aria-controls="mobile-primary-menu"
        onClick={() => setOpen((current) => !current)}
      >
        <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" className="h-5 w-5" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
          {open ? <path d="m6 6 12 12M18 6 6 18" /> : <path d="M4 6h16M4 12h16M4 18h16" />}
        </svg>
      </button>

      {/* Mobile Drawer */}
      {open && (
            <>
              {/* Subtle backdrop overlay for touch-outside dismiss & focus */}
              <div
                className="fixed inset-0 -z-10 bg-black/30 backdrop-blur-xs lg:hidden"
                onClick={closeMenu}
                aria-hidden="true"
              />

                <div
                  id="mobile-primary-menu"
                  className="absolute left-2 right-2 top-full mt-2.5 rounded-2xl border border-white/90 bg-white/98 p-6 shadow-2xl backdrop-blur-2xl lg:hidden"
                >
                  <div className="flex flex-col gap-2">
                    <Link
                      href="/properties"
                      onClick={closeMenu}
                      className="flex items-center justify-between rounded-xl px-4 py-3.5 text-lg font-semibold text-[#0f172a] transition-colors hover:bg-[#faf7ef] active:bg-[#f4efe4]"
                    >
                        <span>Properties</span>
                        <svg className="h-4 w-4 text-[#94a3b8]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                        </svg>
                    </Link>
                    <Link
                      href="/properties?tab=auctions"
                      onClick={closeMenu}
                      className="flex items-center justify-between rounded-xl px-4 py-3.5 text-lg font-semibold text-[#0f172a] transition-colors hover:bg-[#faf7ef] active:bg-[#f4efe4]"
                    >
                      <span>Auctions</span>
                      <svg className="h-4 w-4 text-[#94a3b8]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                      </svg>
                    </Link>
                    <Link
                      href="/how-it-works"
                      onClick={closeMenu}
                      className="flex items-center justify-between rounded-xl px-4 py-3.5 text-lg font-semibold text-[#0f172a] transition-colors hover:bg-[#faf7ef] active:bg-[#f4efe4]"
                    >
                      <span>About</span>
                      <svg className="h-4 w-4 text-[#94a3b8]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                      </svg>
                    </Link>
                    <Link
                      href="/agents"
                      onClick={closeMenu}
                      className="flex items-center justify-between rounded-xl px-4 py-3.5 text-lg font-semibold text-[#0f172a] transition-colors hover:bg-[#faf7ef] active:bg-[#f4efe4]"
                    >
                      <span>Contact</span>
                      <svg className="h-4 w-4 text-[#94a3b8]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
                      </svg>
                    </Link>

                    <div className="mt-3 flex flex-col gap-3 border-t border-[#ece7de] pt-5">
                      {signedIn ? (
                        <Link
                          href="/account"
                          onClick={closeMenu}
                          className="inline-flex min-h-12 items-center justify-center rounded-full border border-[#d8d3c7] text-base font-semibold text-[#1e293b] transition-colors hover:bg-[#faf7ef] active:scale-[0.99]"
                        >
                          My Account
                        </Link>
                      ) : (
                        <Link
                          href={signInPath}
                          onClick={closeMenu}
                          className="inline-flex min-h-12 items-center justify-center rounded-full border border-[#d8d3c7] text-base font-semibold text-[#1e293b] transition-colors hover:bg-[#faf7ef] active:scale-[0.99]"
                        >
                          Sign In
                        </Link>
                      )}
                      <Link
                        href={listingPath}
                        onClick={closeMenu}
                        className="inline-flex min-h-12 items-center justify-center gap-2 rounded-full bg-[#E1C16E] px-6 text-base font-semibold text-[#17272c] shadow-[0_4px_16px_rgba(225,193,110,0.4)] transition-all hover:bg-[#d6b45e] active:scale-[0.99]"
                      >
                        <span>List a property</span>
                        <svg className="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2.4} d="M9 5l7 7-7 7" />
                        </svg>
                      </Link>
                    </div>
                  </div>
                </div>
            </>
      )}
          </>
          );
}
