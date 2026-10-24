import type { AgentApplicationErrors, AgentApplicationFields } from "@/lib/types/agent-verification";

export function validateAgentApplication(input: {
  fullName: string;
  agencyName: string;
  jurisdiction: string;
  credentialName: string;
  credentialNumber: string;
}): { fields: AgentApplicationFields | null; errors: AgentApplicationErrors } {
  const fields: AgentApplicationFields = {
    fullName: input.fullName.trim(),
    agencyName: input.agencyName.trim() || null,
    jurisdiction: input.jurisdiction.trim(),
    credentialName: input.credentialName.trim() || null,
    credentialNumber: input.credentialNumber.trim() || null,
  };
  const errors: AgentApplicationErrors = {};

  if (fields.fullName.length < 2 || fields.fullName.length > 120) errors.fullName = "Enter your full name using 2 to 120 characters.";
  if (fields.agencyName && fields.agencyName.length > 160) errors.agencyName = "Keep your agency or business name under 160 characters.";
  if (fields.jurisdiction.length < 2 || fields.jurisdiction.length > 120) errors.jurisdiction = "Enter the country, state, or other jurisdiction where you work.";
  if (fields.credentialName && fields.credentialName.length > 120) errors.credentialName = "Keep the credential name under 120 characters.";
  if (fields.credentialNumber && fields.credentialNumber.length > 120) errors.credentialNumber = "Keep the credential number under 120 characters.";
  if (Boolean(fields.credentialName) !== Boolean(fields.credentialNumber)) {
    errors.credentialName = "Enter both credential fields, or leave both empty if they do not apply.";
    errors.credentialNumber = errors.credentialName;
  }

  return { fields: Object.keys(errors).length ? null : fields, errors };
}
