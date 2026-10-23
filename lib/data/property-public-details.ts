import { createClient as createSupabaseClient } from "@supabase/supabase-js";
import type { ListingType } from "@/lib/types/property";
import type { PublicAgentProfile } from "@/lib/types/agent";

type PublicDisclosure = {
  id: string;
  status: "VERIFIED";
  disclosure_date: string | null;
  disclosure_statement: string | null;
};

type PublicStructuralReport = {
  id: string;
  disclosure_id: string;
  inspector_name: string | null;
  inspection_date: string | null;
};

type PublicIssue = {
  id: string;
  structural_report_id: string;
  title: string;
  description: string | null;
  severity: "LOW" | "MEDIUM" | "HIGH" | "CRITICAL";
  resolved: boolean;
};

type PublicBuilderRecord = {
  builder_name: string | null;
  builder_license: string | null;
  architect_name: string | null;
  completion_year: number | null;
  plans_available: boolean;
};

type PublicOccupancyRecord = {
  id: string;
  occupied_from: string | null;
  occupied_to: string | null;
  occupancy_type: string;
};

type PublicDocument = {
  id: string;
  document_type: string;
  document_name: string;
  created_at: string;
  visibility: "PUBLIC";
  download_url: string;
};

type PublicImage = { id: string; alt_text: string | null; display_order: number; url: string };

type PublicRentalDetails = {
  deposit_amount: number | null;
  lease_duration_months: number | null;
  pets_allowed: boolean | null;
  utilities_included: boolean | null;
  parking_available: boolean | null;
  availability_date: string | null;
};

export type PropertyPublicDetails = {
  agent: PublicAgentProfile | null;
  disclosures: PublicDisclosure[];
  reports: Array<PublicStructuralReport & { issues: PublicIssue[] }>;
  builder: PublicBuilderRecord | null;
  occupancy: PublicOccupancyRecord[];
  documents: PublicDocument[];
  rental: PublicRentalDetails | null;
  images: PublicImage[];
  hasImageRecords: boolean;
};

function createAnonymousClient() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

  if (!url || !key) {
    throw new Error("Supabase public configuration is unavailable.");
  }

  return createSupabaseClient(url, key, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });
}

function throwIfError(label: string, error: { message: string } | null) {
  if (error) {
    throw new Error(`Failed to fetch public ${label}: ${error.message}`);
  }
}

/**
 * Fetches only public-facing related records with an anonymous client. This
 * keeps owner-only authenticated RLS policies from revealing draft records.
 */
export async function getPropertyPublicDetails(
  propertyId: string,
  agentId: string | null,
  listingType: ListingType,
): Promise<PropertyPublicDetails> {
  const supabase = createAnonymousClient();

  const [disclosuresResult, imagesResult, builderResult, occupancyResult, documentsResult, rentalResult, agentResult] =
    await Promise.all([
      supabase
        .from("property_disclosures")
        .select("id, status, disclosure_date, disclosure_statement")
        .eq("property_id", propertyId)
        .eq("status", "VERIFIED"),
      supabase
        .from("property_images")
        .select("id, storage_path, alt_text, display_order")
        .eq("property_id", propertyId)
        .order("display_order", { ascending: true }),
      supabase
        .from("builder_records")
        .select("builder_name, builder_license, architect_name, completion_year, plans_available")
        .eq("property_id", propertyId)
        .maybeSingle(),
      supabase
        .from("occupancy_records")
        .select("id, occupied_from, occupied_to, occupancy_type")
        .eq("property_id", propertyId)
        .order("occupied_from", { ascending: false }),
      supabase
        .from("property_documents")
        .select("id, document_type, document_name, created_at, visibility, storage_path")
        .eq("property_id", propertyId)
        .order("created_at", { ascending: false }),
      listingType === "RENT" || listingType === "BOTH"
        ? supabase
            .from("rental_details")
            .select("deposit_amount, lease_duration_months, pets_allowed, utilities_included, parking_available, availability_date")
            .eq("property_id", propertyId)
            .maybeSingle()
        : Promise.resolve({ data: null, error: null }),
      agentId
        ? supabase
            .from("agent_profiles")
            .select("id, display_name, avatar_url")
            .eq("id", agentId)
            .not("display_name", "is", null)
            .maybeSingle()
        : Promise.resolve({ data: null, error: null }),
    ]);

  throwIfError("disclosures", disclosuresResult.error);
  throwIfError("property image records", imagesResult.error);
  throwIfError("builder records", builderResult.error);
  throwIfError("occupancy history", occupancyResult.error);
  throwIfError("document metadata", documentsResult.error);
  throwIfError("rental details", rentalResult.error);
  throwIfError("public agent profile", agentResult.error);

  const imageRecords = imagesResult.data ?? [];
  const imagePaths = imageRecords.map((image) => image.storage_path);
  const { data: signedImages, error: imagesSignError } = imagePaths.length
    ? await supabase.storage.from("property-images").createSignedUrls(imagePaths, 300)
    : { data: [], error: null };
  throwIfError("property image URLs", imagesSignError);
  const imageUrls = new Map((signedImages ?? []).map((image) => [image.path, image.signedUrl]));
  const images: PublicImage[] = imageRecords.flatMap((image) => {
    const url = imageUrls.get(image.storage_path);
    return url ? [{ id: image.id, alt_text: image.alt_text, display_order: image.display_order, url }] : [];
  });

  const documentRecords = documentsResult.data ?? [];
  const documentPaths = documentRecords.map((document) => document.storage_path);
  const { data: signedDocuments, error: documentsSignError } = documentPaths.length
    ? await supabase.storage.from("property-documents").createSignedUrls(documentPaths, 300)
    : { data: [], error: null };
  throwIfError("public document URLs", documentsSignError);
  const documentUrls = new Map((signedDocuments ?? []).map((document) => [document.path, document.signedUrl]));

  const disclosures = (disclosuresResult.data ?? []) as unknown as PublicDisclosure[];
  const disclosureIds = disclosures.map((disclosure) => disclosure.id);

  let reports: PublicStructuralReport[] = [];
  if (disclosureIds.length > 0) {
    const { data, error } = await supabase
      .from("structural_reports")
      .select("id, disclosure_id, inspector_name, inspection_date")
      .in("disclosure_id", disclosureIds);
    throwIfError("structural reports", error);
    reports = (data ?? []) as unknown as PublicStructuralReport[];
  }

  let issues: PublicIssue[] = [];
  if (reports.length > 0) {
    const { data, error } = await supabase
      .from("property_issues")
      .select("id, structural_report_id, title, description, severity, resolved")
      .in("structural_report_id", reports.map((report) => report.id))
      .order("created_at", { ascending: false });
    throwIfError("report findings", error);
    issues = (data ?? []) as unknown as PublicIssue[];
  }

  const rawAgent = agentResult.data as unknown as {
    id: string;
    display_name: string | null;
    avatar_url: string | null;
  } | null;
  const agent = rawAgent?.display_name?.trim()
    ? {
        id: rawAgent.id,
        display_name: rawAgent.display_name.trim(),
        avatar_url: rawAgent.avatar_url,
      }
    : null;

  return {
    agent,
    disclosures,
    reports: reports.map((report) => ({
      ...report,
      issues: issues.filter((issue) => issue.structural_report_id === report.id),
    })),
    builder: builderResult.data as unknown as PublicBuilderRecord | null,
    occupancy: (occupancyResult.data ?? []) as unknown as PublicOccupancyRecord[],
    documents: documentRecords.flatMap((document) => {
      const url = documentUrls.get(document.storage_path);
      return url && document.visibility === "PUBLIC"
        ? [{ id: document.id, document_type: document.document_type, document_name: document.document_name, created_at: document.created_at, visibility: "PUBLIC" as const, download_url: url }]
        : [];
    }) as PublicDocument[],
    rental: rentalResult.data as unknown as PublicRentalDetails | null,
    images,
    hasImageRecords: imageRecords.length > 0,
  };
}
