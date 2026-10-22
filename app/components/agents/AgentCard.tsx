import type { PublicAgentProfile } from "@/lib/types/agent";

function getAvatarUrl(value: string | null): string | null {
  if (!value) return null;
  try {
    const url = new URL(value);
    return url.protocol === "https:" ? url.toString() : null;
  } catch {
    return null;
  }
}

function getInitials(name: string): string {
  return name.trim().split(/\s+/).slice(0, 2).map((part) => part.charAt(0).toUpperCase()).join("");
}

export default function AgentCard({ agent }: { agent: PublicAgentProfile }) {
  const avatarUrl = getAvatarUrl(agent.avatar_url);

  return (
    <article className="overflow-hidden rounded-2xl border border-[#e4dfd5] bg-white shadow-[0_8px_24px_rgba(11,31,38,0.04)]">
      <div className="relative flex aspect-[16/9] items-center justify-center overflow-hidden bg-[#e9ede6]">
        {avatarUrl ? (
          <>
            {/* Arbitrary HTTPS avatar hosts are supported without widening Next image host configuration. */}
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={avatarUrl} alt={`Portrait of ${agent.display_name}`} width={640} height={360} loading="lazy" decoding="async" referrerPolicy="no-referrer" className="absolute inset-0 h-full w-full object-cover" />
          </>
        ) : (
          <span aria-hidden="true" className="flex h-24 w-24 items-center justify-center rounded-full bg-[#d7e2d8] font-display text-3xl font-semibold text-[#385b4b]">
            {getInitials(agent.display_name)}
          </span>
        )}
        <span className="absolute left-4 top-4 inline-flex items-center gap-1.5 rounded-full border border-[#d9e6da] bg-white/95 px-3 py-1 text-xs font-semibold text-[#37634d]">
          <svg aria-hidden="true" viewBox="0 0 20 20" fill="none" className="h-3.5 w-3.5"><path d="m4.5 10.2 3.4 3.4 7.7-7.8" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" /></svg>
          Verified profile
        </span>
      </div>
      <div className="p-5 sm:p-6">
        <p className="text-xs font-semibold uppercase tracking-[0.14em] text-[#6c7b70]">Propvault agent</p>
        <h2 className="mt-2 font-display text-2xl font-semibold leading-snug text-[#203c32]">{agent.display_name}</h2>
        <p className="mt-3 border-t border-[#eceee8] pt-3 text-sm leading-6 text-[#66746a]">Public agent profile</p>
      </div>
    </article>
  );
}
