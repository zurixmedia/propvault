"use client";

import Link from "next/link";
import { useActionState } from "react";
import type { ListingFormState } from "@/lib/types/agent-listing-form";

export type ListingEditorValues = {
  title: string;
  description: string;
  listing_type: "SALE" | "RENT" | "BOTH";
  property_type: string;
  price: number | string | null;
  rent_price: number | string | null;
  bedrooms: number | string | null;
  bathrooms: number | string | null;
  size_sqm: number | string | null;
  address: string;
  city: string;
  state: string;
  country: string;
};

const emptyValues: ListingEditorValues = {
  title: "",
  description: "",
  listing_type: "SALE",
  property_type: "",
  price: "",
  rent_price: "",
  bedrooms: "",
  bathrooms: "",
  size_sqm: "",
  address: "",
  city: "",
  state: "",
  country: "",
};

const inputClass = "mt-2 min-h-12 w-full rounded-xl border border-[#dcd7cc] bg-white px-4 text-sm text-[#20353a] outline-none transition focus:border-[#9b7618] focus:ring-2 focus:ring-[#c9a227]/20";
const labelClass = "block text-sm font-semibold text-[#263c42]";

function Field({
  name,
  label,
  value,
  type = "text",
  hint,
  required = false,
  step,
  min,
  max,
  error,
}: {
  name: string;
  label: string;
  value: string | number | null;
  type?: string;
  hint?: string;
  required?: boolean;
  step?: string;
  min?: string;
  max?: string;
  error?: string;
}) {
  const errorId = `${name}-error`;
  return (
    <div>
      <label htmlFor={name} className={labelClass}>{label}{required && <span className="ml-1 text-[#9b7618]" aria-hidden="true">*</span>}</label>
      {type === "textarea" ? (
        <textarea id={name} name={name} defaultValue={value ?? ""} rows={5} aria-invalid={Boolean(error)} aria-describedby={error ? errorId : undefined} className={`${inputClass} min-h-32 py-3 leading-6`} />
      ) : (
        <input id={name} name={name} type={type} defaultValue={value ?? ""} required={required} step={step} min={min} max={max} aria-invalid={Boolean(error)} aria-describedby={error ? errorId : undefined} className={inputClass} />
      )}
      {hint && <p className="mt-1.5 text-xs leading-5 text-[#748084]">{hint}</p>}
      {error && <p id={errorId} className="mt-1.5 text-xs font-medium text-[#9a4439]">{error}</p>}
    </div>
  );
}

export default function ListingEditorForm({
  action,
  initialValues,
  propertyId,
  mode,
}: {
  action: (state: ListingFormState, formData: FormData) => Promise<ListingFormState>;
  initialValues?: Partial<ListingEditorValues>;
  propertyId?: string;
  mode: "create" | "edit";
}) {
  const [state, formAction, pending] = useActionState(action, { message: null });
  const values = { ...emptyValues, ...initialValues };

  return (
    <form action={formAction} className="space-y-6">
      {propertyId && <input type="hidden" name="property_id" value={propertyId} />}

      {state.message && (
        <p role="alert" className="rounded-xl border border-[#e7c5bc] bg-[#fff4f0] px-4 py-3 text-sm leading-6 text-[#783d34]">{state.message}</p>
      )}

      <section aria-labelledby="listing-basics" className="rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-7">
        <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">01 · The listing</p>
        <h2 id="listing-basics" className="mt-2 font-display text-2xl font-semibold text-[#172f35]">Start with the essentials</h2>
        <p className="mt-2 text-sm leading-6 text-[#69777a]">A clear title and accurate description help people understand the property.</p>
        <div className="mt-6 grid gap-5 sm:grid-cols-2">
          <div className="sm:col-span-2"><Field name="title" label="Property title" value={values.title} required error={state.fieldErrors?.title} /></div>
          <Field name="property_type" label="Property type" value={values.property_type} required hint="For example, apartment, house, or land." error={state.fieldErrors?.property_type} />
          <div>
            <label htmlFor="listing_type" className={labelClass}>Listing type<span className="ml-1 text-[#9b7618]" aria-hidden="true">*</span></label>
            <select id="listing_type" name="listing_type" defaultValue={values.listing_type} aria-invalid={Boolean(state.fieldErrors?.listing_type)} aria-describedby={state.fieldErrors?.listing_type ? "listing_type-error" : undefined} className={inputClass}>
              <option value="SALE">For sale</option>
              <option value="RENT">For rent</option>
              <option value="BOTH">Sale or rent</option>
            </select>
            {state.fieldErrors?.listing_type && <p id="listing_type-error" className="mt-1.5 text-xs font-medium text-[#9a4439]">{state.fieldErrors.listing_type}</p>}
          </div>
          <div className="sm:col-span-2"><Field name="description" label="Description" type="textarea" value={values.description} hint="Share only details you can verify. You can add a description later." /></div>
        </div>
      </section>

      <section aria-labelledby="listing-price-location" className="rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-7">
        <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">02 · Price and place</p>
        <h2 id="listing-price-location" className="mt-2 font-display text-2xl font-semibold text-[#172f35]">Where it is, what it costs</h2>
        <p className="mt-2 text-sm leading-6 text-[#69777a]">Prices are stored without a currency field in the current listing model.</p>
        <div className="mt-6 grid gap-5 sm:grid-cols-2">
          <Field name="price" label="Sale price" type="number" min="0" step="0.01" value={values.price} hint="Leave blank if not applicable." error={state.fieldErrors?.price} />
          <Field name="rent_price" label="Monthly rent" type="number" min="0" step="0.01" value={values.rent_price} hint="Leave blank if not applicable." error={state.fieldErrors?.rent_price} />
          <div className="sm:col-span-2"><Field name="address" label="Street address" value={values.address} /></div>
          <Field name="city" label="City" value={values.city} />
          <Field name="state" label="State or region" value={values.state} />
          <Field name="country" label="Country" value={values.country} />
        </div>
      </section>

      <section aria-labelledby="listing-specifications" className="rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-7">
        <p className="text-xs font-semibold uppercase tracking-[0.15em] text-[#806316]">03 · Property details</p>
        <h2 id="listing-specifications" className="mt-2 font-display text-2xl font-semibold text-[#172f35]">Add the details you have</h2>
        <p className="mt-2 text-sm leading-6 text-[#69777a]">Optional fields can stay blank until you have confirmed information.</p>
        <div className="mt-6 grid gap-5 sm:grid-cols-3">
          <Field name="bedrooms" label="Bedrooms" type="number" min="0" step="1" value={values.bedrooms} error={state.fieldErrors?.bedrooms} />
          <Field name="bathrooms" label="Bathrooms" type="number" min="0" step="0.1" value={values.bathrooms} error={state.fieldErrors?.bathrooms} />
          <Field name="size_sqm" label="Floor area (m²)" type="number" min="0" step="0.01" value={values.size_sqm} error={state.fieldErrors?.size_sqm} />
        </div>
      </section>

      <div className="flex flex-col-reverse gap-3 sm:flex-row sm:items-center sm:justify-between">
        <Link href="/agent/dashboard" className="inline-flex min-h-11 items-center justify-center rounded-lg px-4 text-sm font-semibold text-[#58676a] transition-colors hover:bg-[#efede7] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">Cancel</Link>
        <button type="submit" disabled={pending} className="inline-flex min-h-12 items-center justify-center rounded-lg bg-[#0b1f26] px-6 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] disabled:cursor-wait disabled:opacity-65 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618]">
          {pending ? "Saving draft…" : mode === "create" ? "Save as draft" : "Save changes"}
        </button>
      </div>
      <p className="text-center text-xs leading-5 text-[#748084]">Saving here does not publish the listing or submit it for review.</p>
    </form>
  );
}
