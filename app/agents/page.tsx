import AgentCard from "@/app/components/agents/AgentCard";
import Footer from "@/app/components/layout/Footer";
import { getPublicAgentProfiles } from "@/lib/data/agents";

export default async function AgentsPage() {
  let agents = null;
  let hasError = false;

  try {
    agents = await getPublicAgentProfiles();
  } catch (error) {
    console.error("Unable to load the public agent directory.", error);
    hasError = true;
  }

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <section className="mx-auto max-w-7xl px-5 pb-8 pt-12 sm:px-8 sm:pb-10 sm:pt-16 lg:px-10 lg:pt-20">
        <div className="flex flex-col gap-5 border-b border-[#e7e2d8] pb-7 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[#53745f]">Propvault · trusted local experts</p>
            <h1 className="mt-2 max-w-3xl font-display text-4xl font-semibold leading-tight tracking-tight text-[#203c32] sm:text-5xl">Good work starts with the right person.</h1>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-[#69766d] sm:text-base sm:leading-7">Browse public agent profiles approved for the Propvault directory.</p>
          </div>
          <p className="inline-flex shrink-0 items-center gap-2 self-start rounded-full bg-[#e6eee5] px-4 py-2 text-xs font-semibold text-[#42614d] sm:self-auto">
            <span aria-hidden="true" className="h-2 w-2 rounded-full bg-[#64896e]" />
            Profiles with approved verification
          </p>
        </div>

        <section aria-labelledby="agent-directory-heading" aria-live="polite" className="pt-6 sm:pt-8">
          <h2 id="agent-directory-heading" className="sr-only">Agent directory</h2>
          {hasError ? (
            <div role="alert" className="rounded-2xl border border-[#e7d7d0] bg-white px-6 py-12 text-center">
              <h3 className="font-display text-2xl font-semibold text-[#203c32]">The directory could not be loaded</h3>
              <p className="mx-auto mt-3 max-w-lg text-sm leading-6 text-[#69766d]">Please try again in a moment.</p>
              <a href="/agents" className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[#365c49] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#294b39] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Reload directory</a>
            </div>
          ) : agents && agents.length > 0 ? (
            <div className="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
              {agents.map((agent) => <AgentCard key={agent.id} agent={agent} />)}
            </div>
          ) : (
            <div className="rounded-2xl border border-dashed border-[#d6d0c4] bg-white/75 px-6 py-12 text-center sm:px-10">
              <h3 className="font-display text-2xl font-semibold text-[#203c32]">No public agent profiles yet</h3>
              <p className="mx-auto mt-3 max-w-lg text-sm leading-6 text-[#69766d]">Profiles will appear here when they have an approved verification record and a public display name.</p>
            </div>
          )}
        </section>
      </section>
      <Footer />
    </main>
  );
}
