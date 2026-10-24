export type AgentApplicationStatus = "PENDING" | "CHANGES_REQUESTED" | "REJECTED" | "VERIFIED";

export type AgentApplicationFields = {
  fullName: string;
  agencyName: string | null;
  jurisdiction: string;
  credentialName: string | null;
  credentialNumber: string | null;
};

export type AgentApplicationErrors = Partial<Record<keyof AgentApplicationFields, string>>;
