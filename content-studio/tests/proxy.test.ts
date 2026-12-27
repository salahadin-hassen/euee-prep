/** proxy.ts run for real: who is sent where, and with which cookies. */
import assert from "node:assert/strict";
import { after, before, describe, it } from "node:test";

process.env.NEXT_PUBLIC_SUPABASE_URL = "https://proxytest.supabase.co";
process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY = "test-publishable";
const { NextRequest } = await import("next/server.js");
const { proxy } = await import("../proxy.ts");

const b64 = (v: object) => Buffer.from(JSON.stringify(v)).toString("base64url");
let aal = "aal2";
const token = (exp: number) => `${b64({ alg: "HS256" })}.${b64({ sub: "u1", exp, aal, amr: [] })}.c2ln`;
/** A stored session that expired an hour ago, so Supabase refreshes it. */
const expired = () => {
  const exp = Math.floor(Date.now() / 1000) - 3600;
  return `base64-${b64({ access_token: token(exp), refresh_token: "old", expires_at: exp, expires_in: 3600, token_type: "bearer", user: { id: "u1" } })}`;
};
const visit = (path: string, cookie?: string) =>
  proxy(new NextRequest(`https://studio.test${path}`, cookie ? { headers: { cookie: `sb-proxytest-auth-token=${cookie}` } } : undefined));

describe("proxy", () => {
  const realFetch = globalThis.fetch;
  before(() => {
    globalThis.fetch = (async (url: string | URL | Request) => {
      const path = String(url instanceof Request ? url.url : url);
      if (path.includes("/token?grant_type=refresh_token")) {
        const exp = Math.floor(Date.now() / 1000) + 3600;
        return Response.json({ access_token: token(exp), refresh_token: "new", expires_at: exp, expires_in: 3600, token_type: "bearer", user: { id: "u1" } });
      }
      if (path.includes("/user")) return Response.json({ id: "u1", aud: "authenticated" });
      throw new Error(`unexpected request ${path}`);
    }) as typeof fetch;
  });
  after(() => { globalThis.fetch = realFetch; });

  it("sends signed-out visitors to sign in and back to the same page, query included", async () => {
    for (const path of ["/papers", "/papers/biology-2016-natural_science?from=x", "/papers/add"]) {
      const r = await visit(path);
      assert.equal(r.status, 307, path);
      const to = new URL(r.headers.get("location")!);
      assert.equal(to.pathname, "/login");
      assert.deepEqual([...to.searchParams], [["next", path]]);
    }
  });
  it("leaves the sign-in page and the app's endpoints alone", async () => {
    for (const path of ["/login", "/privacy", "/api/published-papers", "/api/papers/x/1.0.0/download"]) assert.equal((await visit(path)).headers.get("location"), null, path);
  });
  it("keeps a session refreshed on the way through a redirect", async () => {
    const r = await visit("/login", expired());
    assert.equal(new URL(r.headers.get("location")!).pathname, "/papers");
    assert.match(r.headers.get("set-cookie") ?? "", /sb-proxytest-auth-token/);
  });
  it("does not count a password alone as signed in", async () => {
    aal = "aal1";
    try {
      const page = await visit("/papers/add", expired());
      assert.equal(new URL(page.headers.get("location")!).pathname, "/login");
      assert.match(page.headers.get("set-cookie") ?? "", /sb-proxytest-auth-token/);
      assert.equal((await visit("/login", expired())).headers.get("location"), null);
    } finally {
      aal = "aal2";
    }
  });
});
