create extension if not exists "pgcrypto";

-- =========================================================
-- ENUMS
-- =========================================================

create type listing_type as enum (
  'SALE',
  'RENT',
  'BOTH'
);

create type property_status as enum (
  'DRAFT',
  'PUBLISHED',
  'ARCHIVED'
);

create type disclosure_status as enum (
  'DRAFT',
  'SUBMITTED',
  'VERIFIED',
  'REJECTED'
);

create type issue_severity as enum (
  'LOW',
  'MEDIUM',
  'HIGH',
  'CRITICAL'
);

create type verification_status as enum (
  'PENDING',
  'VERIFIED',
  'REJECTED'
);

-- =========================================================
-- PROFILES
-- =========================================================

create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- AGENTS
-- =========================================================

create table agent_profiles (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references profiles(id) on delete cascade,
  license_number text unique,
  bio text,
  specializations text[],
  years_experience integer,
  deal_count integer not null default 0,
  rating numeric(3,2),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table agent_verifications (
  id uuid primary key default gen_random_uuid(),
  agent_id uuid not null references agent_profiles(id) on delete cascade,
  status verification_status not null default 'PENDING',
  verified_at timestamptz,
  verified_by uuid references profiles(id) on delete set null,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- PROPERTIES
-- =========================================================

create table properties (
  id uuid primary key default gen_random_uuid(),

  agent_id uuid references agent_profiles(id) on delete set null,

  title text not null,
  description text,

  listing_type listing_type not null,
  property_type text not null,

  price numeric(14,2),
  rent_price numeric(14,2),

  bedrooms integer,
  bathrooms numeric(4,1),
  size_sqm numeric(10,2),

  address text,
  city text,
  state text,
  country text,

  status property_status not null default 'DRAFT',

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- PROPERTY IMAGES
-- =========================================================

create table property_images (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id) on delete cascade,

  storage_path text not null,
  alt_text text,
  display_order integer not null default 0,

  created_at timestamptz not null default now()
);

-- =========================================================
-- PROPERTY DISCLOSURE
-- =========================================================

create table property_disclosures (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null unique references properties(id) on delete cascade,

  status disclosure_status not null default 'DRAFT',
  disclosure_date date,
  disclosure_statement text,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- STRUCTURAL REPORT
-- =========================================================

create table structural_reports (
  id uuid primary key default gen_random_uuid(),
  disclosure_id uuid not null unique references property_disclosures(id) on delete cascade,

  overall_score integer,
  electrical_grade text,
  plumbing_grade text,
  hvac_grade text,
  roof_grade text,

  inspector_name text,
  inspection_date date,
  report_reference text,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint structural_score_range
    check (overall_score is null or overall_score between 0 and 100)
);

-- =========================================================
-- PROPERTY ISSUES
-- =========================================================

create table property_issues (
  id uuid primary key default gen_random_uuid(),
  structural_report_id uuid not null references structural_reports(id) on delete cascade,

  title text not null,
  description text,
  severity issue_severity not null,

  resolved boolean not null default false,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- BUILDER & HISTORY
-- =========================================================

create table builder_records (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null unique references properties(id) on delete cascade,

  builder_name text,
  builder_license text,
  architect_name text,
  completion_year integer,
  plans_available boolean not null default false,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- OCCUPANCY HISTORY
-- =========================================================

create table occupancy_records (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id) on delete cascade,

  occupied_from date,
  occupied_to date,
  occupancy_type text,
  notes text,

  created_at timestamptz not null default now()
);

-- =========================================================
-- PROPERTY DOCUMENTS
-- =========================================================

create table property_documents (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id) on delete cascade,

  document_type text not null,
  document_name text not null,
  storage_path text not null,

  created_at timestamptz not null default now()
);

-- =========================================================
-- RENTAL DETAILS
-- =========================================================

create table rental_details (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null unique references properties(id) on delete cascade,

  deposit_amount numeric(14,2),
  lease_duration_months integer,

  pets_allowed boolean,
  utilities_included boolean,
  parking_available boolean,

  availability_date date,

  maintenance_response text,
  building_management text,
  tenant_concerns text,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- =========================================================
-- INDEXES
-- =========================================================

create index properties_status_idx
  on properties(status);

create index properties_listing_type_idx
  on properties(listing_type);

create index properties_city_idx
  on properties(city);

create index properties_property_type_idx
  on properties(property_type);

create index properties_agent_id_idx
  on properties(agent_id);

create index property_images_property_id_idx
  on property_images(property_id);

create index property_issues_structural_report_id_idx
  on property_issues(structural_report_id);

create index occupancy_records_property_id_idx
  on occupancy_records(property_id);

create index property_documents_property_id_idx
  on property_documents(property_id);