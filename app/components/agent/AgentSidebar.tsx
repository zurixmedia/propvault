import Link from "next/link";

export default function AgentSidebar({ activePath }: { activePath: string }) {
  const navItems = [
    { label: "Dashboard", href: "/agent/dashboard" },
    { label: "My Listings", href: "/agent/listings" },
    { label: "Verification", href: "/agent/onboarding" },
    { label: "Messages", href: "/account" },
    { label: "Settings", href: "/account" },
  ];

  return (
    <aside className="hidden w-56 shrink-0 flex-col bg-[#1a3d2b] lg:flex">
      {/* Logo */}
      <div className="flex items-center gap-2.5 px-5 py-6">
        <svg className="h-7 w-7 text-[#f7f4ed]" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={1.7} d="M3 9.75L12 3l9 6.75V21a.75.75 0 0 1-.75.75H15a.75.75 0 0 1-.75-.75v-4.5a.75.75 0 0 0-.75-.75h-3a.75.75 0 0 0-.75.75V21a.75.75 0 0 1-.75.75H3.75A.75.75 0 0 1 3 21V9.75Z" />
        </svg>
        <span className="font-display text-lg font-semibold text-[#f7f4ed]">PropVault</span>
      </div>

      {/* Nav */}
      <nav className="flex-1 px-3 pb-4" aria-label="Agent navigation">
        <ul className="space-y-0.5">
          {navItems.map(({ label, href }) => {
            const isActive = activePath === href;
            return (
              <li key={`${label}-${href}`}>
                <Link
                  href={href}
                  className={`flex min-h-10 items-center rounded-lg px-3 text-sm font-medium transition-colors ${
                    isActive
                      ? "bg-[#2d6045] text-white"
                      : "text-white/70 hover:bg-[#2d6045]/60 hover:text-white"
                  }`}
                  aria-current={isActive ? "page" : undefined}
                >
                  {label}
                </Link>
              </li>
            );
          })}
        </ul>
      </nav>

      {/* Logout */}
      <div className="border-t border-white/10 px-3 py-4">
        <form action="/auth/logout" method="post">
          <button
            type="submit"
            className="flex min-h-10 w-full items-center rounded-lg px-3 text-sm font-medium text-white/60 transition-colors hover:bg-[#2d6045]/60 hover:text-white"
          >
            Logout
          </button>
        </form>
      </div>
    </aside>
  );
}
