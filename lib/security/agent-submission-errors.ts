const stage7SchemaErrorCodes = new Set(["PGRST202", "PGRST205", "42883", "42P01"]);

export function isMissingAgentApplicationSchema(code: string | null | undefined): boolean {
  return Boolean(code && stage7SchemaErrorCodes.has(code));
}

export function getAgentSubmissionErrorMessage(code: string | null | undefined): string {
  if (isMissingAgentApplicationSchema(code)) {
    return "The application system is not fully installed yet. No application was submitted. Please contact Propvault support.";
  }
  if (code === "23505") {
    return "A pending application may already exist. Refresh this page to check its status.";
  }
  if (code === "28000") {
    return "Your session or email confirmation could not be verified. Sign in again, confirm your email, and retry.";
  }
  if (code === "22023") {
    return "Some application details are not valid. Review the fields and try again.";
  }
  if (code === "55000") {
    return "This application cannot be submitted in its current status. Refresh the page to see the latest status.";
  }
  return "Your application was not submitted. No success was recorded. Please review the form and try again.";
}
