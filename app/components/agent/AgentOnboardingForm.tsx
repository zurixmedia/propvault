"use client";

import Link from "next/link";
import { useActionState } from "react";
import { createAgentProfileAction, type AgentOnboardingState } from "@/app/agent/onboarding/actions";

const initialState: AgentOnboardingState = {};
const fieldClass = "mt-2 min-h-12 w-full rounded-lg border border-[#d9d4c9] bg-white px-4 text-sm text-[#172f35] outline-none focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40";
const labelClass = "block text-sm font-medium text-[#263c42]";

type InitialApplication = {
  full_name?: string | null;
  agency_name?: string | null;
  jurisdiction?: string | null;
  credential_name?: string | null;
  credential_number?: string | null;
};

export default function AgentOnboardingForm({
  initialFullName,
  initialDisplayName,
  initialApplication,
}: {
  initialFullName: string;
  initialDisplayName: string;
  initialApplication?: InitialApplication | null;
}) {
  const [state, action, pending] = useActionState(createAgentProfileAction, initialState);
  return (
    <form action={action} className="mt-7 space-y-5">
      {state.message && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm leading-6 text-red-800">{state.message}</p>}
      <label htmlFor="onboarding-full-name" className={labelClass}>Full legal name
        <input id="onboarding-full-name" name="full_name" type="text" autoComplete="name" required minLength={2} maxLength={120} defaultValue={initialApplication?.full_name ?? initialFullName} aria-invalid={Boolean(state.fieldErrors?.fullName)} className={fieldClass} />
        <span className="mt-1 block text-xs font-normal text-[#68777a]">Used to review your agent application and account details.</span>
        {state.fieldErrors?.fullName && <span className="mt-1 block text-xs text-red-700">{state.fieldErrors.fullName}</span>}
      </label>
      <label htmlFor="onboarding-display-name" className={labelClass}>Agent display name
        <input id="onboarding-display-name" name="display_name" type="text" required minLength={2} maxLength={100} defaultValue={initialDisplayName || initialFullName} className={fieldClass} />
        <span className="mt-1 block text-xs font-normal text-[#68777a]">This may appear publicly only if your profile is approved.</span>
      </label>
      <label htmlFor="onboarding-agency" className={labelClass}>Agency or business name <span className="font-normal text-[#68777a]">(optional)</span>
        <input id="onboarding-agency" name="agency_name" type="text" autoComplete="organization" maxLength={160} defaultValue={initialApplication?.agency_name ?? ""} aria-invalid={Boolean(state.fieldErrors?.agencyName)} className={fieldClass} />
        {state.fieldErrors?.agencyName && <span className="mt-1 block text-xs text-red-700">{state.fieldErrors.agencyName}</span>}
      </label>
      <label htmlFor="onboarding-jurisdiction" className={labelClass}>Operating jurisdiction
        <input id="onboarding-jurisdiction" name="jurisdiction" type="text" autoComplete="country-name" required minLength={2} maxLength={120} placeholder="Country, state, or region" defaultValue={initialApplication?.jurisdiction ?? ""} aria-invalid={Boolean(state.fieldErrors?.jurisdiction)} className={fieldClass} />
        <span className="mt-1 block text-xs font-normal text-[#68777a]">Tell reviewers where you work so they can understand which credentials may apply.</span>
        {state.fieldErrors?.jurisdiction && <span className="mt-1 block text-xs text-red-700">{state.fieldErrors.jurisdiction}</span>}
      </label>
      <fieldset className="rounded-xl border border-[#e4dfd5] p-4 sm:p-5">
        <legend className="px-2 text-sm font-semibold text-[#263c42]">Professional licence or credential <span className="font-normal text-[#68777a]">(if applicable)</span></legend>
        <p className="text-xs leading-5 text-[#68777a]">These details are private to you and authorized reviewers. Enter the credential name and number together, or leave both empty if they do not apply. Submission does not mean the credential has been independently verified.</p>
        <label htmlFor="onboarding-credential-name" className={`${labelClass} mt-4`}>Credential name
          <input id="onboarding-credential-name" name="credential_name" type="text" maxLength={120} defaultValue={initialApplication?.credential_name ?? ""} aria-invalid={Boolean(state.fieldErrors?.credentialName)} className={fieldClass} />
          {state.fieldErrors?.credentialName && <span className="mt-1 block text-xs text-red-700">{state.fieldErrors.credentialName}</span>}
        </label>
        <label htmlFor="onboarding-credential-number" className={`${labelClass} mt-4`}>Credential or licence number
          <input id="onboarding-credential-number" name="credential_number" type="text" autoComplete="off" maxLength={120} defaultValue={initialApplication?.credential_number ?? ""} aria-invalid={Boolean(state.fieldErrors?.credentialNumber)} className={fieldClass} />
          {state.fieldErrors?.credentialNumber && <span className="mt-1 block text-xs text-red-700">{state.fieldErrors.credentialNumber}</span>}
        </label>
      </fieldset>
      <div className="flex flex-wrap gap-3 pt-1">
        <button type="submit" disabled={pending} className="inline-flex min-h-12 flex-1 items-center justify-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">{pending ? "Submitting your application…" : "Submit for verification"}</button>
        <Link href="/properties" className="inline-flex min-h-12 items-center justify-center rounded-lg border border-[#d9d4c9] px-5 text-sm font-semibold text-[#365c49] hover:bg-[#faf9f5] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Browse properties</Link>
      </div>
    </form>
  );
}
