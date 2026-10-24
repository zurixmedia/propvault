"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useLayoutEffect, useRef, useState } from "react";

const primaryLinks = [
  { label: "Properties", href: "/properties", matches: (path: string) => path === "/properties" || path.startsWith("/properties/") },
  { label: "Agents", href: "/agents", matches: (path: string) => path === "/agents" || path.startsWith("/agents/") },
  { label: "How it works", href: "/how-it-works", matches: (path: string) => path === "/how-it-works" || path.startsWith("/how-it-works/") },
];

const actionClass = "inline-flex min-h-11 items-center justify-center rounded-lg px-4 text-sm font-semibold transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]";

function PrimaryLinks({
  mobile = false,
  enabled = true,
  onNavigate,
}: {
  mobile?: boolean;
  enabled?: boolean;
  onNavigate?: () => void;
}) {
  const pathname = usePathname();
  const containerRef = useRef<HTMLDivElement>(null);
  const linkRefs = useRef<Array<HTMLAnchorElement | null>>([]);
  const [indicator, setIndicator] = useState<{ x: number; y: number; width: number; height: number } | null>(null);
  const activeIndex = primaryLinks.findIndex((link) => link.matches(pathname));

  useLayoutEffect(() => {
    if (!enabled || activeIndex < 0) return;

    const container = containerRef.current;
    const activeLink = linkRefs.current[activeIndex];
    if (!container || !activeLink) return;

    const updateIndicator = () => {
      if (activeLink.offsetWidth === 0) return;
      const containerRect = container.getBoundingClientRect();
      const linkRect = activeLink.getBoundingClientRect();
      setIndicator({
        x: linkRect.left - containerRect.left,
        y: linkRect.top - containerRect.top,
        width: linkRect.width,
        height: linkRect.height,
      });
    };

    updateIndicator();
    window.addEventListener("resize", updateIndicator);
    const observer = new ResizeObserver(updateIndicator);
    observer.observe(container);
    observer.observe(activeLink);

    return () => {
      window.removeEventListener("resize", updateIndicator);
      observer.disconnect();
    };
  }, [activeIndex, enabled]);

  return (
    <div ref={containerRef} className={`relative ${mobile ? "grid gap-1" : "inline-flex items-center gap-x-7"}`}>
      {indicator && enabled && activeIndex >= 0 && (
        <span
          aria-hidden="true"
          className="pointer-events-none absolute left-0 top-0 z-0 rounded-full border border-[#ddd8ce]/90 bg-white/60 shadow-[0_4px_14px_rgba(11,31,38,0.08),inset_0_1px_0_rgba(255,255,255,0.9)] backdrop-blur-md transition-[transform,width,height] duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] motion-reduce:transition-none"
          style={{
            width: indicator.width,
            height: indicator.height,
            transform: `translate3d(${indicator.x}px, ${indicator.y}px, 0)`,
          }}
        />
      )}
      {primaryLinks.map((link, index) => {
        const active = index === activeIndex;
        return (
          <Link
            key={link.href}
            ref={(node) => { linkRefs.current[index] = node; }}
            href={link.href}
            onClick={onNavigate}
            aria-current={active ? "page" : undefined}
            className={`relative z-10 inline-flex min-h-11 items-center rounded-full px-3 text-sm font-medium transition-colors hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] ${mobile ? "w-full" : ""} ${active ? "text-[#17343a]" : "text-[#344a50]"}`}
          >
            {link.label}
          </Link>
        );
      })}
    </div>
  );
}

export default function NavbarMenu({ signedIn, listingPath }: { signedIn: boolean; listingPath: string }) {
  const [open, setOpen] = useState(false);
  const signInPath = "/auth/login?next=%2Fagent%2Fonboarding";

  function closeMenu() {
    setOpen(false);
  }

  return (
    <>
      <div className="hidden lg:block">
        <PrimaryLinks />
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
        <PrimaryLinks mobile enabled={open} onNavigate={closeMenu} />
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
