import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { checkProduction } from "../scripts/production-canary.ts";

const HSTS = { "strict-transport-security": "max-age=63072000" };
function fakeFetch(papers: object[], pack: { status: number; bytes: number } = { status: 200, bytes: 10 }): typeof fetch {
  return (async (url: string | URL | Request) => {
    const u = String(url);
    if (u.endsWith("/api/published-papers")) return new Response(JSON.stringify({ papers }), { status: 200, headers: HSTS });
    return new Response(new Uint8Array(pack.bytes), { status: pack.status });
  }) as typeof fetch;
}
const paper = (i: number, extra: object = {}) => ({ pack_id: `p${i}`, pack_version: "1.0.0", size_bytes: 10, download_url: `https://x.invalid/${i}`, ...extra });
const catalog = (n: number, extra: (i: number) => object = () => ({})) => Array.from({ length: n }, (_, i) => paper(i, extra(i)));
const free = (n: number) => catalog(n, () => ({ access: "trial" }));

describe("production canary", () => {
  it("passes a healthy catalog", async () => assert.deepEqual(await checkProduction("https://s.invalid", fakeFetch(free(52))), []));
  it("fails when papers are not marked free or paid", async () => {
    for (const [marked, count] of [[0, 52], [51, 1]]) {
      const f = await checkProduction("https://s.invalid", fakeFetch(catalog(52, (i) => (i < marked ? { access: "trial" } : {}))));
      assert.equal(f.length, 1);
      assert.match(f[0], new RegExp(`^${count} papers are not marked free or paid`));
    }
  });
  it("fails a shrunken catalog", async () => {
    assert.match((await checkProduction("https://s.invalid", fakeFetch(free(40))))[0], /40 papers/);
  });
  it("fails a pack of the wrong size", async () => {
    assert.match((await checkProduction("https://s.invalid", fakeFetch(free(52), { status: 200, bytes: 3 })))[0], /3 bytes/);
  });
  it("fails tiered mode with no free paper", async () => {
    const f = await checkProduction("https://s.invalid", fakeFetch(catalog(52, () => ({ access: "paid", download_url: undefined }))));
    assert.ok(f.some((m) => /none of 52 papers is free/.test(m)), f.join("; "));
  });
  it("passes tiered mode with free papers", async () => {
    // Paid downloads answer 401 without an account, on any day.
    const open = fakeFetch(catalog(52, (i) => ({ access: i === 3 ? "trial" : "paid" })));
    const guarded = (async (url: string) => (/\/(?!3$)\d+$/.test(String(url)) ? new Response("no", { status: 401 }) : open(url))) as typeof fetch;
    assert.deepEqual(await checkProduction("https://s.invalid", guarded), []);
  });
  it("fails when nothing can be downloaded", async () => {
    const f = await checkProduction("https://s.invalid", fakeFetch(catalog(52, () => ({ access: "trial", download_url: undefined }))));
    assert.ok(f.some((m) => /no pack was tried/.test(m)), f.join("; "));
  });
});
