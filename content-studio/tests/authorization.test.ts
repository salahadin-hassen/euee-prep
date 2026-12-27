import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { APP_ROLES, isAdminRole } from "../lib/auth/roles.ts";
import { requireAdmin, signInStep } from "../lib/auth/staff.ts";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

describe("role boundaries", () => {
  it("only owners and admins count as admins", () => {
    assert.deepEqual(APP_ROLES.filter(isAdminRole), ["owner", "admin"]);
  });

  it("every studio page sits behind the admin check, and shows nothing without it", () => {
    const layout = readFileSync(resolve(process.cwd(), "app/(studio)/layout.tsx"), "utf8");
    assert.match(layout, /if \(await signInStep\(supabase\) !== "done"\) redirect\("\/login"\);/);
    assert.match(layout, /const \{ error \} = await requireAdmin\(supabase, /);
    assert.match(layout, /\{error \? <section>[\s\S]*<\/section> : children\}/);
  });
});

describe("admin check of server actions", () => {
  const client = (user: object | null, profile: { data: unknown; error: unknown }, level: string | null = "aal2") => ({
    auth: {
      getUser: async () => ({ data: { user } }),
      mfa: { getAuthenticatorAssuranceLevel: async () => ({ data: level && { currentLevel: level } }) },
    },
    from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => profile }) }) }),
  }) as unknown as Parameters<typeof requireAdmin>[0];
  const as = (role: string) => requireAdmin(client({ id: "u1" }, { data: { role }, error: null }), "publish");

  it("lets owners and admins through, nobody else", async () => {
    for (const role of ["owner", "admin"]) assert.deepEqual(await as(role), { userId: "u1", error: null });
    for (const role of ["reviewer", "uploader", "pending", ""]) assert.equal((await as(role)).error, "Only admins can publish.");
  });
  it("refuses when signed out, without a profile, or when the role cannot be read", async () => {
    assert.match((await requireAdmin(client(null, { data: { role: "owner" }, error: null }), "publish")).error ?? "", /signed in/);
    assert.match((await requireAdmin(client({ id: "u1" }, { data: null, error: null }), "publish")).error ?? "", /Only admins/);
    assert.match((await requireAdmin(client({ id: "u1" }, { data: null, error: { message: "down" } }), "publish")).error ?? "", /could not be checked/);
  });
  it("refuses an owner who gave only the password, or whose level cannot be read", async () => {
    const owner = { data: { role: "owner" }, error: null };
    for (const level of ["aal1", null]) {
      const r = await requireAdmin(client({ id: "u1" }, owner, level), "publish");
      assert.equal(r.userId, null);
      assert.match(r.error ?? "", /authenticator/);
    }
  });
  it("knows which sign-in step comes next", async () => {
    const none = { data: null, error: null };
    const linked = { id: "u1", factors: [{ status: "verified" }] };
    assert.equal(await signInStep(client(null, none)), "password");
    assert.equal(await signInStep(client({ id: "u1" }, none, "aal1")), "set-up");
    assert.equal(await signInStep(client({ id: "u1", factors: [{ status: "unverified" }] }, none, "aal1")), "set-up");
    assert.equal(await signInStep(client(linked, none, "aal1")), "code");
    assert.equal(await signInStep(client(linked, none, null)), "code");
    assert.equal(await signInStep(client(linked, none)), "done");
  });
});

describe("Supabase client configuration", () => {
  it("server client uses cookies from request", () => {
    const serverSource = readFileSync(resolve(process.cwd(), "lib/supabase/server.ts"), "utf8");
    assert.ok(serverSource.includes("cookies()"), "server client must use next/headers cookies");
    assert.ok(serverSource.includes("createServerClient"), "server client must use createServerClient");
  });

  it("browser client uses createBrowserClient", () => {
    const clientSource = readFileSync(resolve(process.cwd(), "lib/supabase/client.ts"), "utf8");
    assert.ok(clientSource.includes("createBrowserClient"), "browser client must use createBrowserClient");
  });

  it("proxy creates Supabase client with cookie forwarding", () => {
    const proxySource = readFileSync(resolve(process.cwd(), "proxy.ts"), "utf8");
    assert.ok(proxySource.includes("createServerClient"), "proxy must create Supabase server client");
    assert.ok(proxySource.includes("getAll"), "proxy must read cookies via getAll");
    assert.ok(proxySource.includes("setAll"), "proxy must write cookies via setAll");
  });
});
