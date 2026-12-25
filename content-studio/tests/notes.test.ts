/** Study notes (lib/notes.ts): who may download, and what an admin may publish. */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import JSZip from "jszip";
import { handleNotesDownload, latestNotes, publishNotes, readNotesZip, type NotesDownloadDeps } from "../lib/notes.ts";

const PRODUCTION = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };
const TOKEN = "student-token-aaaaaaaaaaaaaaaaaaaa";

const auth = (token?: string) => new Headers(token ? { authorization: `Bearer ${token}` } : {});

function deps(o: { entitled?: boolean | { error: true }; found?: boolean; verdict?: Awaited<ReturnType<NotesDownloadDeps["recordDownload"]>> } = {}) {
  const calls: string[] = [];
  const d: NotesDownloadDeps = {
    access: {
      resolveUser: async (t) => (t === TOKEN ? { id: "user-a", email: null, isStudent: true } : null),
      hasEntitlement: async () => o.entitled ?? true,
    },
    findNotes: async (s, v) => { calls.push(`find:${s}@${v}`); return { found: o.found ?? true }; },
    recordDownload: async (a) => { calls.push(`record:${a.packId}`); return o.verdict ?? { allowed: true, reason: null }; },
    signUrl: async (path, ttl) => { calls.push(`sign:${path}:${ttl}`); return `https://storage.example/${path}`; },
    warn: () => { calls.push("warn"); },
  };
  return { d, calls };
}

async function zip(doc: unknown, name = "notes.json"): Promise<Uint8Array> {
  return new JSZip().file(name, JSON.stringify(doc)).generateAsync({ type: "uint8array" });
}
const UNIT = { unit: 1, title: "Acids", sections: [{ title: "One", blocks: [{ text: "x" }] }] };
const doc = (o: Record<string, unknown> = {}) =>
  ({ format: 1, subject: "chemistry", version: "1.0.0", grades: [{ grade: 12, units: [UNIT] }], ...o });

describe("notes download", () => {
  it("a student with the unlock is sent to a one-minute link, through the limiter", async () => {
    const { d, calls } = deps();
    const r = await handleNotesDownload("chemistry", "1.0.0", auth(TOKEN), d, PRODUCTION);
    assert.equal(r.status, 302);
    assert.equal(r.headers["Cache-Control"], "no-store");
    assert.deepEqual(calls, ["find:chemistry@1.0.0", "record:notes-chemistry", "sign:notes/chemistry/1.0.0.zip:60"]);
  });

  it("everyone else is refused, whatever the paper mode, and nothing is looked up or signed", async () => {
    for (const [token, entitled, status] of [
      [undefined, true, 401], ["forged-token-xxxxxxxxxxxxxxxxxxxx", true, 401], [TOKEN, false, 403], [TOKEN, { error: true }, 502],
    ] as const) {
      for (const mode of ["tiered", undefined]) {
        const { d, calls } = deps({ entitled });
        const r = await handleNotesDownload("chemistry", "1.0.0", auth(token), d, { ...PRODUCTION, PAPER_ACCESS_MODE: mode });
        assert.equal(r.status, status);
        assert.deepEqual(calls, []);
      }
    }
  });

  it("refuses bad names, unknown versions, previews and floods", async () => {
    const run = (s: string, v: string, o = {}, env: Record<string, string> = PRODUCTION) =>
      handleNotesDownload(s, v, auth(TOKEN), deps(o).d, env).then((r) => r.status);
    assert.equal(await run("../papers", "1.0.0"), 400);
    assert.equal(await run("chemistry", "latest"), 400);
    assert.equal(await run("chemistry", "9.0.0", { found: false }), 404);
    assert.equal(await run("chemistry", "1.0.0", {}, { ...PRODUCTION, VERCEL_ENV: "preview" }), 403);
    assert.equal(await run("chemistry", "1.0.0", { verdict: { allowed: false, reason: "install_hour" } }), 429);
    assert.equal(await run("chemistry", "1.0.0", { verdict: { error: true } }), 302);
  });
});

describe("notes publishing", () => {
  function studio(versions: string[], failInsert = false) {
    const calls: string[] = [];
    return {
      calls,
      from: () => ({
        select: () => ({ eq: async () => ({ data: versions.map((version) => ({ version })), error: null }) }),
        insert: async (row: { version: string }) => { calls.push(`insert:${row.version}`); return { error: failInsert ? {} : null }; },
      }),
      storage: { from: (b: string) => ({ upload: async (p: string) => { calls.push(`upload:${b}/${p}`); return { error: null }; } }) },
    };
  }

  it("uploads, then lists, a version newer than the last", async () => {
    const s = studio(["1.0.0", "1.9.0"]);
    const r = await publishNotes(s, await zip(doc({ version: "1.10.0" })), PRODUCTION);
    assert.ok("published" in r && r.published.unit_count === 1);
    assert.deepEqual(s.calls, ["upload:published-papers/notes/chemistry/1.10.0.zip", "insert:1.10.0"]);
  });

  it("never replaces a version students may have", async () => {
    for (const version of ["1.0.0", "0.9.0"]) {
      const s = studio(["1.0.0"]);
      assert.ok("error" in (await publishNotes(s, await zip(doc({ version })), PRODUCTION)));
      assert.deepEqual(s.calls, []);
    }
  });

  it("a read-only preview publishes nothing", async () => {
    const s = studio([]);
    assert.ok("error" in (await publishNotes(s, await zip(doc()), { VERCEL_ENV: "preview" })));
    assert.deepEqual(s.calls, []);
  });

  it("refuses files the app could not show, and the free sample", async () => {
    const bad = [
      new TextEncoder().encode("not a zip"),
      await zip(doc(), "content-pack.json"),
      await zip(doc({ format: 2 })),
      await zip(doc({ subject: "../x" })),
      await zip(doc({ version: "1" })),
      await zip(doc({ grades: [] })),
      await zip(doc({ grades: [{ grade: 12, units: [UNIT, { unit: 2, title: "Locked" }] }] })),
    ];
    for (const bytes of bad) await assert.rejects(readNotesZip(bytes));
  });

  it("lists the newest version by number, not by text", () => {
    const rows = ["1.9.0", "1.10.0"].map((version) => ({ subject_slug: "chemistry", version }));
    assert.deepEqual(latestNotes(rows).map((r) => r.version), ["1.10.0"]);
  });
});
