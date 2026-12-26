import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { canAccessAdminSurface, canAccessReviewerSurface, dashboardPath, isAdminRole, isStaffRole, APP_ROLES } from "../lib/auth/roles.ts";
import { requireAdmin } from "../lib/auth/staff.ts";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

describe("role boundaries", () => {
  it("limits the admin surface to owner and admin", () => {
    assert.equal(isAdminRole("owner"), true);
    assert.equal(isAdminRole("admin"), true);
    assert.equal(canAccessAdminSurface("reviewer"), false);
    assert.equal(canAccessAdminSurface("uploader"), false);
  });

  it("routes all roles to /projects", () => {
    for (const role of APP_ROLES) {
      assert.equal(dashboardPath(role), "/projects");
    }
    assert.equal(canAccessReviewerSurface("reviewer"), true);
  });

  it("allows reviewer and uploader to access reviewer surface", () => {
    assert.equal(canAccessReviewerSurface("reviewer"), true);
    assert.equal(canAccessReviewerSurface("uploader"), true);
    assert.equal(canAccessReviewerSurface("admin"), true);
    assert.equal(canAccessReviewerSurface("owner"), true);
  });

  it("denies reviewer and uploader from admin surface", () => {
    assert.equal(canAccessAdminSurface("reviewer"), false);
    assert.equal(canAccessAdminSurface("uploader"), false);
  });

  it("a new sign-up (pending) or a student (no profile) is not staff and gets no surface", () => {
    assert.equal(isStaffRole("pending"), false);
    assert.equal(isStaffRole(null), false);
    assert.equal(isStaffRole("student"), false);
    assert.equal(canAccessReviewerSurface("pending"), false);
    assert.equal(canAccessAdminSurface("pending"), false);
    for (const r of ["owner", "admin", "reviewer", "uploader"]) assert.equal(isStaffRole(r), true);
  });

  it("the studio layout refuses anyone without a staff role", () => {
    const layout = readFileSync(resolve(process.cwd(), "app/(studio)/layout.tsx"), "utf8");
    assert.match(layout, /if \(!profile \|\| !isStaffRole\(profile\.role\)\)/);
  });

  it("has four staff roles plus pending", () => {
    assert.deepEqual(APP_ROLES, ["owner", "admin", "reviewer", "uploader", "pending"]);
  });

  it("dashboardPath returns /projects for all roles", () => {
    for (const role of APP_ROLES) {
      const path = dashboardPath(role);
      assert.equal(path, "/projects", `Unexpected dashboard path for ${role}: ${path}`);
    }
  });
});

describe("admin check of server actions", () => {
  const client = (user: object | null, profile: { data: unknown; error: unknown }) => ({
    auth: { getUser: async () => ({ data: { user } }) },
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
