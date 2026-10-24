import { NextRequest, NextResponse } from "next/server";
import { readConfirmationCallbackParams } from "@/lib/auth/redirects";
import { createClient } from "@/lib/supabase/server";

function loginRedirect(request: NextRequest, nextPath: string, auth: string) {
  const url = new URL("/auth/login", request.url);
  url.searchParams.set("next", nextPath);
  url.searchParams.set("auth", auth);
  return NextResponse.redirect(url);
}

export async function GET(request: NextRequest) {
  const { nextPath, providerError, code } = readConfirmationCallbackParams(request.nextUrl.searchParams);
  if (providerError) {
    return loginRedirect(request, nextPath, providerError === "otp_expired" ? "confirmation-expired" : "confirmation-invalid");
  }

  if (!code) return loginRedirect(request, nextPath, "confirmation-invalid");

  const supabase = await createClient();
  const { error: exchangeError } = await supabase.auth.exchangeCodeForSession(code);
  if (exchangeError) {
    const auth = exchangeError.code === "otp_expired" ? "confirmation-expired" : "confirmation-invalid";
    return loginRedirect(request, nextPath, auth);
  }

  const { data: { user }, error: userError } = await supabase.auth.getUser();
  if (userError || !user) return loginRedirect(request, nextPath, "confirmation-invalid");

  const fullName = typeof user.user_metadata?.full_name === "string"
    ? user.user_metadata.full_name.trim().slice(0, 120)
    : "";
  if (fullName) {
    const { data: profile, error: profileError } = await supabase
      .from("profiles")
      .update({ full_name: fullName })
      .eq("id", user.id)
      .select("id")
      .maybeSingle();
    if (profileError || !profile) {
      return NextResponse.redirect(new URL("/account/profile?notice=profile-save-failed", request.url));
    }
  }

  return NextResponse.redirect(new URL(nextPath, request.url));
}
