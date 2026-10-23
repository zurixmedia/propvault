import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import Footer from "@/app/components/layout/Footer";
import ListingEditorForm, { type ListingEditorValues } from "@/app/components/agent/ListingEditorForm";
import PropertyMediaManager, { type ManagedCleanup, type ManagedDocument, type ManagedImage } from "@/app/components/agent/PropertyMediaManager";
import { updateListingAction } from "@/app/agent/listings/actions";
import { getAgentDashboardAccess } from "@/lib/data/agent-dashboard";
import { isValidUuid } from "@/lib/data/properties";
import { createClient } from "@/lib/supabase/server";
import { authPathWithNext } from "@/lib/auth/redirects";

export default async function EditAgentListingPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!isValidUuid(id)) notFound();

  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect(authPathWithNext("/auth/login", `/agent/listings/${id}/edit`));

  const access = await getAgentDashboardAccess(supabase, user.id);
  if (!access || access.latestVerificationStatus !== "VERIFIED") redirect("/agent/dashboard");

  const { data: property, error: propertyError } = await supabase
    .from("properties")
    .select("id, agent_id, title, description, listing_type, property_type, price, rent_price, bedrooms, bathrooms, size_sqm, address, city, state, country, status")
    .eq("id", id)
    .eq("agent_id", access.agent.id)
    .maybeSingle();

  if (propertyError) throw new Error(`Could not load your listing: ${propertyError.message}`);
  if (!property) notFound();

  const { data: rentalDetails, error: rentalError } = await supabase
    .from("rental_details")
    .select("deposit_amount, lease_duration_months, pets_allowed, utilities_included, parking_available, availability_date")
    .eq("property_id", property.id)
    .maybeSingle();
  if (rentalError) throw new Error(`Could not load rental details: ${rentalError.message}`);

  const [
    { data: imageRows, error: imagesError },
    { data: documentRows, error: documentsError },
    { data: cleanupRows, error: cleanupError },
  ] = await Promise.all([
    supabase.from("property_images").select("id, storage_path, alt_text, display_order, created_at").eq("property_id", property.id).order("display_order", { ascending: true }),
    supabase.from("property_documents").select("id, storage_path, document_type, document_name, visibility, created_at").eq("property_id", property.id).order("created_at", { ascending: false }),
    supabase.from("property_media_cleanup_queue").select("id, reason, created_at").eq("property_id", property.id).order("created_at", { ascending: true }),
  ]);
  if (imagesError) throw new Error(`Could not load property images: ${imagesError.message}`);
  if (documentsError) throw new Error(`Could not load property documents: ${documentsError.message}`);
  if (cleanupError) throw new Error(`Could not load pending media cleanup: ${cleanupError.message}`);

  const imagePaths = (imageRows ?? []).map((image) => image.storage_path);
  const documentPaths = (documentRows ?? []).map((document) => document.storage_path);
  const [{ data: imageUrls, error: imageSignError }, { data: documentUrls, error: documentSignError }] = await Promise.all([
    imagePaths.length ? supabase.storage.from("property-images").createSignedUrls(imagePaths, 300) : Promise.resolve({ data: [], error: null }),
    documentPaths.length ? supabase.storage.from("property-documents").createSignedUrls(documentPaths, 300) : Promise.resolve({ data: [], error: null }),
  ]);
  if (imageSignError) throw new Error(`Could not prepare property image previews: ${imageSignError.message}`);
  if (documentSignError) throw new Error(`Could not prepare property document links: ${documentSignError.message}`);

  const signedImageMap = new Map((imageUrls ?? []).map((item) => [item.path, item.signedUrl]));
  const signedDocumentMap = new Map((documentUrls ?? []).map((item) => [item.path, item.signedUrl]));
  const images: ManagedImage[] = (imageRows ?? []).flatMap((image) => {
    const url = signedImageMap.get(image.storage_path);
    return url ? [{ id: image.id, altText: image.alt_text, displayOrder: image.display_order, createdAt: image.created_at, url }] : [];
  });
  const documents: ManagedDocument[] = (documentRows ?? []).map((document) => ({
    id: document.id,
    documentType: document.document_type,
    documentName: document.document_name,
    visibility: document.visibility,
    createdAt: document.created_at,
    url: signedDocumentMap.get(document.storage_path) ?? null,
  }));
  const cleanupItems: ManagedCleanup[] = (cleanupRows ?? []).map((item) => ({ id: item.id, reason: item.reason, createdAt: item.created_at }));

  let disclosureStatus: string | null = null;
  if (property.status === "PUBLISHED") {
    const { data: disclosure, error: disclosureError } = await supabase
      .from("property_disclosures")
      .select("status")
      .eq("property_id", property.id)
      .maybeSingle();
    if (disclosureError) throw new Error(`Could not confirm listing edit permissions: ${disclosureError.message}`);
    disclosureStatus = disclosure?.status ?? null;
    if (disclosureStatus !== "VERIFIED") redirect("/agent/dashboard?notice=published-read-only");
  }

  const values: ListingEditorValues = {
    title: property.title,
    description: property.description ?? "",
    listing_type: property.listing_type,
    property_type: property.property_type,
    price: property.price,
    rent_price: property.rent_price,
    bedrooms: property.bedrooms,
    bathrooms: property.bathrooms,
    size_sqm: property.size_sqm,
    address: property.address ?? "",
    city: property.city ?? "",
    state: property.state ?? "",
    country: property.country ?? "",
    deposit_amount: rentalDetails?.deposit_amount ?? "",
    lease_duration_months: rentalDetails?.lease_duration_months ?? "",
    pets_allowed: rentalDetails?.pets_allowed ?? "",
    utilities_included: rentalDetails?.utilities_included ?? "",
    parking_available: rentalDetails?.parking_available ?? "",
    availability_date: rentalDetails?.availability_date ?? "",
  };

  return (
    <main className="min-h-screen bg-[#f7f5ef] text-[#0b1f26]">
      <div className="mx-auto max-w-4xl px-5 pb-16 pt-8 sm:px-8 sm:pb-20 sm:pt-12">
        <Link href="/agent/dashboard" className="inline-flex min-h-10 items-center gap-2 text-sm font-semibold text-[#725810] underline decoration-[#c9a227]/50 underline-offset-4 hover:text-[#0b1f26] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[#9b7618]"><span aria-hidden="true">←</span> Dashboard</Link>
        <header className="mb-8 mt-6 border-b border-[#e7e2d8] pb-7 sm:mb-10 sm:mt-8 sm:pb-9">
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Agent workspace · edit listing</p>
          <h1 className="mt-3 break-words font-display text-4xl font-semibold leading-tight tracking-tight text-[#172f35] sm:text-5xl">Refine the property details.</h1>
          <p className="mt-4 max-w-2xl text-sm leading-6 text-[#58676a] sm:text-base sm:leading-7">Changes are saved to this listing without changing its current status.</p>
        </header>
        <ListingEditorForm action={updateListingAction} initialValues={values} propertyId={property.id} mode="edit" />
        <PropertyMediaManager propertyId={property.id} initialImages={images} initialDocuments={documents} initialCleanup={cleanupItems} />
      </div>
      <Footer />
    </main>
  );
}
