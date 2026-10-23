"use client";

import { useActionState } from "react";
import type { AccountProfileState } from "@/app/account/profile/actions";

export default function AccountProfileForm({
  action,
  initialFullName,
}: {
  action: (state: AccountProfileState, formData: FormData) => Promise<AccountProfileState>;
  initialFullName: string;
}) {
  const [state, formAction, pending] = useActionState(action, {});

  return (
    <form action={formAction} className="mt-8 space-y-5">
      <label htmlFor="account-full-name" className="block text-sm font-medium text-[#263c42]">
        Full name
        <input id="account-full-name" name="full_name" type="text" autoComplete="name" required minLength={2} maxLength={120} defaultValue={initialFullName} className="mt-2 min-h-12 w-full rounded-lg border border-[#d9d4c9] bg-white px-4 text-sm text-[#172f35] outline-none transition focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40" />
      </label>
      {state.error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-800">{state.error}</p>}
      <div className="flex flex-wrap gap-3">
        <button type="submit" disabled={pending} className="inline-flex min-h-11 items-center rounded-lg bg-[#0b1f26] px-5 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">{pending ? "Saving…" : "Save name"}</button>
      </div>
    </form>
  );
}
