"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";
import { isValidUuid } from "@/lib/data/properties";
import type { ListingType } from "@/lib/types/property";
import type { ListingFormState } from "@/lib/types/agent-listing-form";
import { authPathWithNext } from "@/lib/auth/redirects";

type EditableListingFields = {
  title: string;
  description: string | null;
  listing_type: ListingType;
  property_type: string;
  price: number | null;
  rent_price: number | null;
  bedrooms: number | null;
  bathrooms: number | null;
  size_sqm: number | null;
  address: string | null;
  city: string | null;
  state: string | null;
  country: string | null;
};

type RentalDetailsFields = {
  deposit_amount: number | null;
  lease_duration_months: number | null;
  pets_allowed: boolean | null;
  utilities_included: boolean | null;
  parking_available: boolean | null;
  availability_date: string | null;
};

function textValue(formData: FormData, key: string): string {
  const value = formData.get(key);
  return typeof value === "string" ? value.trim() : "";
}

function nullableText(formData: FormData, key: string): string | null {
  const value = textValue(formData, key);
  return value || null;
}

function parseNumber(
  formData: FormData,
  key: string,
  label: string,
  options: { integer?: boolean; decimals: number; max: number },
  fieldErrors: Record<string, string>,
): number | null {
  const raw = textValue(formData, key);
  if (!raw) return null;
  const value = Number(raw);
  const decimalDigits = raw.includes(".") ? raw.split(".")[1].length : 0;
  if (
    !/^\d+(?:\.\d+)?$/.test(raw) ||
    !Number.isFinite(value) ||
    value < 0 ||
    value > options.max ||
    (options.integer && !Number.isInteger(value)) ||
    decimalDigits > options.decimals
  ) {
    fieldErrors[key] = `${label} must be a non-negative ${options.integer ? "whole number" : `number with up to ${options.decimals} decimal places`}.`;
    return null;
  }
  return value;
}

function parseListingFields(formData: FormData): { fields: EditableListingFields | null; fieldErrors: Record<string, string> } {
  const fieldErrors: Record<string, string> = {};
  const title = textValue(formData, "title");
  const propertyType = textValue(formData, "property_type");
  const rawListingType = textValue(formData, "listing_type");

  if (!title) fieldErrors.title = "Enter a property title.";
  if (!propertyType) fieldErrors.property_type = "Enter a property type.";
  if (!["SALE", "RENT", "BOTH"].includes(rawListingType)) {
    fieldErrors.listing_type = "Choose a valid listing type.";
  }

  const price = parseNumber(formData, "price", "Sale price", { decimals: 2, max: 999_999_999_999.99 }, fieldErrors);
  const rentPrice = parseNumber(formData, "rent_price", "Monthly rent", { decimals: 2, max: 999_999_999_999.99 }, fieldErrors);
  const bedrooms = parseNumber(formData, "bedrooms", "Bedrooms", { integer: true, decimals: 0, max: 2_147_483_647 }, fieldErrors);
  const bathrooms = parseNumber(formData, "bathrooms", "Bathrooms", { decimals: 1, max: 999.9 }, fieldErrors);
  const size = parseNumber(formData, "size_sqm", "Floor area", { decimals: 2, max: 99_999_999.99 }, fieldErrors);

  const description = nullableText(formData, "description");
  const address = nullableText(formData, "address");
  const city = nullableText(formData, "city");
  const state = nullableText(formData, "state");
  const country = nullableText(formData, "country");
  if (title.length > 160) fieldErrors.title = "Keep the property title under 160 characters.";
  if (propertyType.length > 100) fieldErrors.property_type = "Keep the property type under 100 characters.";
  if (description && description.length > 5000) fieldErrors.description = "Keep the description under 5,000 characters.";
  if (address && address.length > 250) fieldErrors.address = "Keep the street address under 250 characters.";
  if (city && city.length > 120) fieldErrors.city = "Keep the city under 120 characters.";
  if (state && state.length > 120) fieldErrors.state = "Keep the state or region under 120 characters.";
  if (country && country.length > 120) fieldErrors.country = "Keep the country under 120 characters.";

  if (Object.keys(fieldErrors).length) return { fields: null, fieldErrors };

  return {
    fields: {
      title,
      description,
      listing_type: rawListingType as ListingType,
      property_type: propertyType,
      price,
      rent_price: rentPrice,
      bedrooms,
      bathrooms,
      size_sqm: size,
      address,
      city,
      state,
      country,
    },
    fieldErrors,
  };
}

function parseRentalDetails(formData: FormData): { fields: RentalDetailsFields | null; fieldErrors: Record<string, string> } {
  const fieldErrors: Record<string, string> = {};
  const deposit = parseNumber(formData, "deposit_amount", "Security deposit", { decimals: 2, max: 999_999_999_999.99 }, fieldErrors);
  const leaseMonths = parseNumber(formData, "lease_duration_months", "Lease duration", { integer: true, decimals: 0, max: 2_147_483_647 }, fieldErrors);
  if (leaseMonths !== null && leaseMonths < 1) fieldErrors.lease_duration_months = "Lease duration must be at least one month.";

  const parseOptionalBoolean = (key: string, label: string): boolean | null => {
    const raw = textValue(formData, key);
    if (!raw) return null;
    if (raw === "true") return true;
    if (raw === "false") return false;
    fieldErrors[key] = `Choose whether ${label.toLowerCase()} is yes or no.`;
    return null;
  };

  const rawDate = textValue(formData, "availability_date");
  let availabilityDate: string | null = rawDate || null;
  if (rawDate) {
    const parsed = new Date(`${rawDate}T00:00:00.000Z`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(rawDate) || Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== rawDate) {
      fieldErrors.availability_date = "Enter a valid availability date.";
      availabilityDate = null;
    }
  }

  const petsAllowed = parseOptionalBoolean("pets_allowed", "Pets allowed");
  const utilitiesIncluded = parseOptionalBoolean("utilities_included", "Utilities included");
  const parkingAvailable = parseOptionalBoolean("parking_available", "Parking available");

  if (Object.keys(fieldErrors).length) return { fields: null, fieldErrors };
  return {
    fields: {
      deposit_amount: deposit,
      lease_duration_months: leaseMonths,
      pets_allowed: petsAllowed,
      utilities_included: utilitiesIncluded,
      parking_available: parkingAvailable,
      availability_date: availabilityDate,
    },
    fieldErrors,
  };
}

function hasRentalDetails(fields: RentalDetailsFields): boolean {
  return Object.values(fields).some((value) => value !== null);
}

async function saveRentalDetails(
  supabase: Awaited<ReturnType<typeof createClient>>,
  propertyId: string,
  fields: RentalDetailsFields,
  appliesToListing: boolean,
) {
  if (appliesToListing && hasRentalDetails(fields)) {
    return supabase
      .from("rental_details")
      .upsert({ property_id: propertyId, ...fields }, { onConflict: "property_id" });
  }

  return supabase.from("rental_details").delete().eq("property_id", propertyId);
}

async function getVerifiedAgentContext(nextPath: string) {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect(authPathWithNext("/auth/login", nextPath));

  const access = await getAgentDashboardAccess(supabase, user.id);
  if (!access || access.latestVerificationStatus !== "VERIFIED") redirect("/agent/dashboard");
  return { supabase, agentId: access.agent.id };
}

export async function createListingDraftAction(
  _previousState: ListingFormState,
  formData: FormData,
): Promise<ListingFormState> {
  const { fields, fieldErrors } = parseListingFields(formData);
  if (!fields) return { message: "Check the highlighted fields and try again.", fieldErrors };
  const { fields: rentalFields, fieldErrors: rentalErrors } = parseRentalDetails(formData);
  if (!rentalFields) return { message: "Check the highlighted rental details and try again.", fieldErrors: rentalErrors };

  const { supabase, agentId } = await getVerifiedAgentContext("/agent/listings/new");
  const { data: property, error } = await supabase.from("properties").insert({
    ...fields,
    agent_id: agentId,
    status: "DRAFT",
  }).select("id").single();

  if (error || !property) {
    return { message: "We couldn’t save this draft. Please review the details and try again." };
  }

  if (fields.listing_type !== "SALE" && hasRentalDetails(rentalFields)) {
    const { error: rentalError } = await supabase.from("rental_details").insert({ property_id: property.id, ...rentalFields });
    if (rentalError) {
      const { error: cleanupError } = await supabase.from("properties").delete().eq("id", property.id).eq("agent_id", agentId).eq("status", "DRAFT");
      if (cleanupError) {
        revalidatePath("/agent/dashboard");
        return { message: "The property draft was created, but its rental details could not be saved. Check your dashboard before creating it again." };
      }
      return { message: "We couldn’t save the rental details, so the draft was removed. Please review the form and try again." };
    }
  }

  revalidatePath("/agent/dashboard");
  redirect("/agent/dashboard?notice=created");
}

export async function updateListingAction(
  _previousState: ListingFormState,
  formData: FormData,
): Promise<ListingFormState> {
  const propertyId = textValue(formData, "property_id");
  if (!isValidUuid(propertyId)) {
    return { message: "This listing could not be identified. Return to your dashboard and reopen it." };
  }

  const { fields, fieldErrors } = parseListingFields(formData);
  if (!fields) return { message: "Check the highlighted fields and try again.", fieldErrors };
  const { fields: rentalFields, fieldErrors: rentalErrors } = parseRentalDetails(formData);
  if (!rentalFields) return { message: "Check the highlighted rental details and try again.", fieldErrors: rentalErrors };

  const { supabase, agentId } = await getVerifiedAgentContext(`/agent/listings/${propertyId}/edit`);
  const { data: ownedProperty, error: ownershipError } = await supabase
    .from("properties")
    .select("id, status")
    .eq("id", propertyId)
    .eq("agent_id", agentId)
    .maybeSingle();

  if (ownershipError || !ownedProperty) {
    return { message: "This listing is not available under your agent profile." };
  }

  if (ownedProperty.status === "PUBLISHED") {
    const { data: disclosure, error: disclosureError } = await supabase
      .from("property_disclosures")
      .select("status")
      .eq("property_id", propertyId)
      .maybeSingle();

    if (disclosureError) {
      return { message: "We couldn’t confirm this listing’s edit permissions. Please try again." };
    }
    if (disclosure?.status !== "VERIFIED") {
      return { message: "This published listing is read-only until its disclosure is verified." };
    }
  }

  const { data: updatedProperty, error: updateError } = await supabase
    .from("properties")
    .update(fields)
    .eq("id", propertyId)
    .eq("agent_id", agentId)
    .select("id")
    .maybeSingle();

  if (updateError || !updatedProperty) {
    return { message: "We couldn’t save these changes. Your listing status was not changed." };
  }

  const { error: rentalError } = await saveRentalDetails(
    supabase,
    propertyId,
    rentalFields,
    fields.listing_type !== "SALE",
  );
  if (rentalError) {
    revalidatePath("/agent/dashboard");
    revalidatePath(`/agent/listings/${propertyId}/edit`);
    if (ownedProperty.status === "PUBLISHED") revalidatePath(`/properties/${propertyId}`);
    return { message: "The property details were saved, but its rental terms could not be saved. Please submit again to retry the rental terms." };
  }

  revalidatePath("/agent/dashboard");
  revalidatePath(`/agent/listings/${propertyId}/edit`);
  if (ownedProperty.status === "PUBLISHED") revalidatePath(`/properties/${propertyId}`);
  redirect("/agent/dashboard?notice=updated");
}
