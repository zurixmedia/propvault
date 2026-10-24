import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { authPathWithNext, confirmationCallbackUrl, readConfirmationCallbackParams, safeInternalRedirect } from "../lib/auth/redirects.ts";

test("auth continuation only accepts local paths", () => {
  assert.equal(safeInternalRedirect("/agent/onboarding?step=1"), "/agent/onboarding?step=1");
  assert.equal(safeInternalRedirect("https://attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("//attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("/\\attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("/account\u0000"), "/account");
  assert.equal(authPathWithNext("/auth/login", "/agent/onboarding"), "/auth/login?next=%2Fagent%2Fonboarding");
});

test("signup confirmation URL preserves the app origin and intended local destination", () => {
  const confirmationUrl = new URL(confirmationCallbackUrl("http://localhost:3000", "/agent/onboarding?source=listing"));
  assert.equal(confirmationUrl.origin, "http://localhost:3000");
  assert.equal(confirmationUrl.pathname, "/auth/callback");
  assert.equal(confirmationUrl.searchParams.get("next"), "/agent/onboarding?source=listing");

  const callbackParams = readConfirmationCallbackParams(new URLSearchParams(confirmationUrl.search + "&code=pkce-code"));
  assert.deepEqual(callbackParams, {
    code: "pkce-code",
    nextPath: "/agent/onboarding?source=listing",
    providerError: null,
  });
});

test("callback reads Supabase errors and rejects external continuations", () => {
  assert.deepEqual(readConfirmationCallbackParams(new URLSearchParams("error_code=otp_expired&next=https%3A%2F%2Fattacker.example")), {
    code: null,
    nextPath: "/account",
    providerError: "otp_expired",
  });
});

test("confirmation callback exchanges the code and only receives sanitized continuations", async () => {
  const callback = await readFile(new URL("../app/auth/callback/route.ts", import.meta.url), "utf8");
  const migration = await readFile(new URL("../supabase/migrations/0006_verified_agent_property_writes.sql", import.meta.url), "utf8");
  assert.match(callback, /exchangeCodeForSession\(code\)/);
  assert.match(callback, /readConfirmationCallbackParams\(request\.nextUrl\.searchParams\)/);
  assert.match(migration, /private\.is_verified_agent\(agent_id\)/);
  assert.match(migration, /private\.is_property_agent\(id\)/);
  assert.match(migration, /private\.can_publish_property\(id, agent_id\)/);
});

test("listing action session expiry preserves the active create or edit route", async () => {
  const actions = await readFile(new URL("../app/agent/listings/actions.ts", import.meta.url), "utf8");
  assert.match(actions, /getVerifiedAgentContext\("\/agent\/listings\/new"\)/);
  assert.match(actions, /getVerifiedAgentContext\(`\/agent\/listings\/\$\{propertyId\}\/edit`\)/);
  assert.match(actions, /authPathWithNext\("\/auth\/login", nextPath\)/);
});
