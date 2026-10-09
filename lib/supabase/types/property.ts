export type ListingType = "SALE" | "RENT" | "BOTH";

export type PropertyStatus = "DRAFT" | "PUBLISHED" | "ARCHIVED";

export type Property = {
  id: string;
  agent_id: string | null;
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
  status: PropertyStatus;
  created_at: string;
  updated_at: string;
};
