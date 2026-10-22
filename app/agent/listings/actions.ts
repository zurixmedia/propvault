"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { createClient } from "@/lib/supabase/server";
import { isValidUuid } from "@/lib/data/properties";
import type { ListingType } from "@/lib/types/property";
import type { ListingFormState } from "@/lib/types/agent-listing-form";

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

  if (Object.keys(fieldErrors).length) return { fields: null, fieldErrors };

  return {
    fields: {
      title,
      description: nullableText(formData, "description"),
      listing_type: rawListingType as ListingType,
      property_type: propertyType,
      price,
      rent_price: rentPrice,
      bedrooms,
      bathrooms,
      size_sqm: size,
      address: nullableText(formData, "address"),
      city: nullableText(formData, "city"),
      state: nullableText(formData, "state"),
      country: nullableText(formData, "country"),
    },
    fieldErrors,
  };
}

async function getVerifiedAgentContext() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect("/auth/login");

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

  const { supabase, agentId } = await getVerifiedAgentContext();
  const { error } = await supabase.from("properties").insert({
    ...fields,
    agent_id: agentId,
    status: "DRAFT",
  });

  if (error) {
    return { message: "We couldn’t save this draft. Please review the details and try again." };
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

  const { supabase, agentId } = await getVerifiedAgentContext();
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

  revalidatePath("/agent/dashboard");
  revalidatePath(`/agent/listings/${propertyId}/edit`);
  if (ownedProperty.status === "PUBLISHED") revalidatePath(`/properties/${propertyId}`);
  redirect("/agent/dashboard?notice=updated");
}
