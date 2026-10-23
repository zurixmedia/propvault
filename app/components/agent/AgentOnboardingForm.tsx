"use client";

import Link from "next/link";
import { useActionState } from "react";
import { createAgentProfileAction, type AgentOnboardingState } from "@/app/agent/onboarding/actions";

const initialState: AgentOnboardingState = {};
const fieldClass = "mt-2 min-h-12 w-full rounded-lg border border-[#d9d4c9] bg-white px-4 text-sm text-[#172f35] outline-none focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40";

export default function AgentOnboardingForm({ initialFullName }: { initialFullName: string }) {
  const [state, action, pending] = useActionState(createAgentProfileAction, initialState);
  return (
    <form action={action} className="mt-7 space-y-5">
      {state.error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm leading-6 text-red-800">{state.error}</p>}
      <label htmlFor="onboarding-full-name" className="block text-sm font-medium text-[#263c42]">Account name
        <input id="onboarding-full-name" name="full_name" type="text" autoComplete="name" required minLength={2} maxLength={120} defaultValue={initialFullName} className={fieldClass} />
        <span className="mt-1 block text-xs font-normal text-[#68777a]">Used for your account details.</span>
      </label>
      <label htmlFor="onboarding-display-name" className="block text-sm font-medium text-[#263c42]">Agent display name
        <input id="onboarding-display-name" name="display_name" type="text" required minLength={2} maxLength={100} defaultValue={initialFullName} className={fieldClass} />
        <span className="mt-1 block text-xs font-normal text-[#68777a]">This name may appear publicly if your profile is approved. Creating a profile does not verify your identity or credentials.</span>
      </label>
      <div className="flex flex-wrap gap-3 pt-1">
        <button type="submit" disabled={pending} className="inline-flex min-h-12 flex-1 items-center justify-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">{pending ? "Saving your profile…" : "Create agent profile"}</button>
        <Link href="/properties" className="inline-flex min-h-12 items-center justify-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
      </div>
    </form>
  );
}
