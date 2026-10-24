const REDIRECT_BASE = "https://propvault.invalid";

/** Return only an application-local path; never forward an external redirect. */
export function safeInternalRedirect(value: string | null | undefined, fallback = "/account"): string {
  if (!value || !value.startsWith("/") || value.startsWith("//") || /[\\\u0000-\u001f]/.test(value)) {
    return fallback;
  }

  try {
    const url = new URL(value, REDIRECT_BASE);
    if (url.origin !== REDIRECT_BASE) return fallback;
    return `${url.pathname}${url.search}${url.hash}`;
  } catch {
    return fallback;
  }
}

export function confirmationCallbackUrl(origin: string, nextPath: string): string {
  const url = new URL("/auth/callback", origin);
  url.searchParams.set("next", safeInternalRedirect(nextPath));
  return url.toString();
}

/** Read Supabase's PKCE callback parameters and keep the continuation local. */
export function readConfirmationCallbackParams(searchParams: URLSearchParams): {
  code: string | null;
  nextPath: string;
  providerError: string | null;
} {
  return {
    code: searchParams.get("code"),
    nextPath: safeInternalRedirect(searchParams.get("next")),
    providerError: searchParams.get("error_code") ?? searchParams.get("error"),
  };
}

export function authPathWithNext(path: string, nextPath: string): string {
  const url = new URL(path, REDIRECT_BASE);
  url.searchParams.set("next", safeInternalRedirect(nextPath));
  return `${url.pathname}${url.search}`;
}
