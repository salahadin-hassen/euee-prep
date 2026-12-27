import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { after, before, describe, it } from "node:test";
import { listHeaders } from "../lib/catalog.ts";
import { CHECK_TIMEOUT_MS, fastStorage, newMemory } from "../lib/fast-storage.ts";
import { downloadLink } from "../lib/paper-download.ts";

const ENV = { R2_ACCOUNT_ID: "a".repeat(32), R2_BUCKET: "papers", R2_ACCESS_KEY_ID: "key-id", R2_SECRET_ACCESS_KEY: "very-secret" };
const PATH = "physics-2016-natural_science/1.0.0.zip";
const FILE = new TextEncoder().encode("a whole paper");

let base = "";
let current: { files: Map<string, Uint8Array>; broken: string | null };
/** As strict as R2: signed, with a length, and whole or not at all. */
const server = createServer(async (req, res) => {
  const { files, broken } = current;
  if (broken === "hangs") return;
  const answer = (status: number, headers = {}) => res.writeHead(status, headers).end();
  const path = req.url!.replace("/papers/", "");
  const chunks: Buffer[] = [];
  for await (const c of req) chunks.push(c as Buffer);
  if (broken === "status") return answer(503);
  if (!/^AWS4-HMAC-SHA256 /.test(req.headers.authorization ?? "")) return answer(403);
  if (req.method === "PUT") {
    if (!req.headers["content-length"]) return answer(411);
    const bytes = Buffer.concat(chunks);
    if (createHash("sha256").update(bytes).digest("hex") !== req.headers["x-amz-content-sha256"]) return answer(400);
    files.set(path, new Uint8Array(bytes));
    return answer(200);
  }
  const file = files.get(path);
  return file ? answer(200, { "content-length": file.byteLength }) : answer(404);
});
before(async () => {
  await new Promise<void>((ready) => { server.listen(0, "127.0.0.1", ready); });
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});
after(() => { server.closeAllConnections(); server.close(); });

/** R2 as a map of files, with switches for what can go wrong. */
function world() {
  const w = {
    files: new Map<string, Uint8Array>(), calls: [] as string[], warnings: [] as string[], later: [] as (() => Promise<void>)[],
    clock: 1_000_000, broken: null as null | "status" | "throws" | "hangs", original: FILE as Uint8Array | null, memory: newMemory(),
  };
  // Every call goes over a real connection, so what R2 would see is what is checked.
  const toServer = (async (url: string, init: RequestInit) => {
    w.calls.push(init.method!);
    if (w.broken === "throws") throw new TypeError("fetch failed");
    current = w;
    return fetch(base + new URL(url).pathname, init);
  }) as unknown as typeof fetch;
  const store = (env: Record<string, string> = ENV) => fastStorage({
    original: async () => w.original, later: (work) => { w.later.push(work); }, warn: (m) => { w.warnings.push(m); }, fetch: toServer, now: () => w.clock,
  }, env, w.memory);
  const get = (headers = {}) => downloadLink({ fast: store(), signUrl: async (p) => `supabase:${p}` }, PATH, FILE.byteLength, new Headers(headers));
  const settle = async () => { for (const work of w.later.splice(0)) await work(); };
  return { w, store, get, settle };
}

describe("fast storage", () => {
  it("is off without its settings, and with a wrong one", () => {
    const { w, store } = world();
    assert.equal(store({}), null);
    assert.equal(store({ ...ENV, R2_ACCOUNT_ID: "evil.example/" }), null);
    assert.equal(w.warnings.length, 1);
  });

  it("serves the original first, copies the file, then serves the copy", async () => {
    const { w, get, settle } = world();
    assert.equal(await get(), `supabase:${PATH}`);
    await settle();
    assert.deepEqual(w.files.get(PATH), FILE);
    const url = new URL(await get() ?? "");
    assert.equal(url.host, `${ENV.R2_ACCOUNT_ID}.r2.cloudflarestorage.com`);
    assert.equal(url.pathname, `/papers/${PATH}`);
    assert.equal(url.searchParams.get("X-Amz-Expires"), "60");
    assert.ok(url.searchParams.get("X-Amz-Signature"));
    assert.ok(!url.href.includes(ENV.R2_SECRET_ACCESS_KEY));
  });

  it("asks R2 once, then trusts the file for a while", async () => {
    const { w, get } = world();
    w.files.set(PATH, FILE);
    await get(); await get(); await get();
    assert.deepEqual(w.calls, ["HEAD"]);
    w.clock += 11 * 60_000;
    await get();
    assert.deepEqual(w.calls, ["HEAD", "HEAD"]);
  });

  it("never serves half a file, and repairs it", async () => {
    const { w, get, settle } = world();
    w.files.set(PATH, FILE.slice(0, 4));
    assert.equal(await get(), `supabase:${PATH}`);
    await settle();
    assert.deepEqual(w.files.get(PATH), FILE);
  });

  it("does not copy an original it could not read whole", async () => {
    for (const original of [null, FILE.slice(0, 4)]) {
      const { w, get, settle } = world();
      w.original = original;
      await get(); await settle();
      assert.equal(w.files.size, 0);
      assert.deepEqual(w.calls, ["HEAD"]);
    }
  });

  it("two students asking at once make one copy", async () => {
    const { w, get } = world();
    await Promise.all([get(), get()]);
    await Promise.all(w.later.splice(0).map((work) => work()));
    assert.equal(w.calls.filter((c) => c === "PUT").length, 1);
  });

  for (const broken of ["status", "throws", "hangs"] as const) {
    it(`falls back when R2 ${broken}, leaves it alone, then tries again`, async () => {
      const { w, get } = world();
      w.files.set(PATH, FILE);
      w.broken = broken;
      const started = Date.now();
      assert.equal(await get(), `supabase:${PATH}`);
      assert.ok(Date.now() - started < CHECK_TIMEOUT_MS + 500);
      assert.equal(await get(), `supabase:${PATH}`);
      assert.deepEqual(w.calls, ["HEAD"], "the second student did not wait for R2");
      w.broken = null;
      w.clock += 61_000;
      assert.match(await get() ?? "", /r2\.cloudflarestorage\.com/);
    });
  }

  it("a phone that could not use the copy gets the original, and the copy is checked again", async () => {
    const { w, get } = world();
    w.files.set(PATH, FILE);
    await get();
    assert.equal(await get({ "X-Download-Source": "backup" }), `supabase:${PATH}`);
    await get();
    assert.deepEqual(w.calls, ["HEAD", "HEAD"]);
  });
});

it("only lists without signed links are shared between students", () => {
  assert.ok(listHeaders(true)["Vercel-CDN-Cache-Control"]);
  assert.equal(listHeaders(false)["Vercel-CDN-Cache-Control"], undefined);
});
