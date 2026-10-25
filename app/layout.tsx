import { Fraunces, Outfit, JetBrains_Mono } from "next/font/google";
import "./globals.css";
import Navbar from "./components/layout/Navbar";

const fraunces = Fraunces({
  variable: "--font-fraunces",
  subsets: ["latin"],
});

const outfit = Outfit({
  variable: "--font-outfit",
  subsets: ["latin"],
});

const jetBrainsMono = JetBrains_Mono({
  variable: "--font-jetbrains-mono",
  subsets: ["latin"],
});

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" data-scroll-behavior="smooth">
      **Propvault — Stage 8.1: Read-only migration reconciliation audit**
      Project directory: `C:\Users\USER\Desktop\propvault` We need to
      investigate a mismatch between the local Supabase migrations and the live
      production database before applying any SQL. **Known live database
      findings:** - `public.profiles`, `public.properties`, and
      `public.agent_verifications` exist. -
      `public.agent_verification_applications` is missing. -
      `public.property_media_cleanup_queue` is missing. - The queried
      `supabase_migrations.schema_migrations` relation returned `NULL`. - The
      live database has existing RLS policies for profiles, properties, and
      agent verifications. - Production uses the Supabase project configured in
      Vercel's `NEXT_PUBLIC_SUPABASE_URL`. **Tasks — inspection only:** 1. Read
      every SQL migration under `supabase/migrations/`, in order, from `0001`
      through `0007`, and read `supabase/STAGE_7_ADMIN_SETUP.md` if present. 2.
      Produce a migration dependency map showing the tables, functions,
      triggers, policies, grants, Storage objects, and schemas each migration
      creates, changes, or assumes already exist. 3. Explain why migrations
      `0005`, `0006`, and `0007` may fail against the known live schema.
      Identify all explicit preflight checks and their failure conditions. 4.
      Identify which existing live objects can be compared with read-only SQL
      queries to establish whether each migration's effects are present. 5.
      Prepare a sequence of read-only SQL catalog queries to inspect migration
      history, table definitions, functions, RLS enablement, grants, policies,
      Storage buckets, and Storage policies. 6. Flag any migration that drops,
      replaces, broadens, or narrows permissions; do not assume existing
      policies are safe just because their names match. 7. Recommend a safe
      deployment plan that accounts for the absent migration-history table and
      potentially partially applied migrations. **Strict restrictions:** - Do
      not edit or create project files. - Do not run migrations, `db push`,
      resets, seed scripts, or any write SQL. - Do not connect to, switch, or
      authenticate to any Supabase project. - Do not read or print
      environment-variable values, credentials, tokens, or secrets. - Do not
      claim to know which migrations are applied remotely. - Do not treat the
      missing migration-history relation as proof that all migrations are
      unapplied. Run no commands that modify the repository or database. Return
      a report with exact file paths and migration references, uncertainties,
      and the recommended next action.
      <body
        className={`${fraunces.variable} ${outfit.variable} ${jetBrainsMono.variable}`}
      >
        <Navbar />
        {children}
      </body>
    </html>
  );
}
