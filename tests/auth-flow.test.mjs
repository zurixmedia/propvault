import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { authPathWithNext, safeInternalRedirect } from "../lib/auth/redirects.ts";

test("auth continuation only accepts local paths", () => {
  assert.equal(safeInternalRedirect("/agent/onboarding?step=1"), "/agent/onboarding?step=1");
  assert.equal(safeInternalRedirect("https://attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("//attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("/\\attacker.example/path"), "/account");
  assert.equal(safeInternalRedirect("/account\u0000"), "/account");
  assert.equal(authPathWithNext("/auth/login", "/agent/onboarding"), "/auth/login?next=%2Fagent%2Fonboarding");
});

test("confirmation callback exchanges the code and only receives sanitized continuations", async () => {
  const callback = await readFile(new URL("../app/auth/callback/route.ts", import.meta.url), "utf8");
  const migration = await readFile(new URL("../supabase/migrations/0006_verified_agent_property_writes.sql", import.meta.url), "utf8");
  assert.match(callback, /exchangeCodeForSession\(code\)/);
  assert.match(callback, /safeInternalRedirect\(request\.nextUrl\.searchParams\.get\("next"\)\)/);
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
