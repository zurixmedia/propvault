import Link from "next/link";
import { createClient } from "@/lib/supabase/server";

export default async function Navbar() {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  return (
    <header className="border-b border-[#e6e1d7] bg-[#fbfaf6] text-[#0b1f26]">
      <nav
        aria-label="Primary navigation"
        className="mx-auto flex max-w-7xl flex-wrap items-center justify-between gap-x-8 gap-y-4 px-5 py-4 sm:px-8 lg:px-10"
      >
        <Link
          href="/"
          className="rounded-sm font-display text-2xl font-bold tracking-tight text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
        >
          Propvault
        </Link>

        <div className="flex flex-wrap items-center gap-x-5 gap-y-2 text-sm font-medium text-[#344a50] sm:gap-x-7">
          <Link
            href="/properties"
            className="rounded-sm hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
          >
            Properties
          </Link>
          <Link
            href="/agents"
            className="rounded-sm hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
          >
            Agents
          </Link>
          <Link
            href="/how-it-works"
            className="rounded-sm hover:text-[#806316] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"
          >
            How It Works
          </Link>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {user ? (
            <Link
              href="/account"
              className="inline-flex min-h-10 items-center rounded-lg bg-[#0b1f26] px-4 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
            >
              My account
            </Link>
          ) : (
            <>
              <Link
                href="/auth/login"
                className="inline-flex min-h-10 items-center rounded-lg px-3 text-sm font-semibold text-[#344a50] hover:bg-[#f0ede5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                Sign in
              </Link>
              <Link
                href="/auth/signup"
                className="inline-flex min-h-10 items-center rounded-lg bg-[#0b1f26] px-4 text-sm font-semibold text-white hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]"
              >
                Create account
              </Link>
            </>
          )}
        </div>
      </nav>
    </header>
  );
}
