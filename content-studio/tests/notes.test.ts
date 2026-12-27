/** Study notes (lib/notes.ts): who may download. */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { handleNotesDownload, latestNotes, type NotesDownloadDeps } from "../lib/notes.ts";

const PRODUCTION = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };
const TOKEN = "student-token-aaaaaaaaaaaaaaaaaaaa";

const auth = (token?: string) => new Headers(token ? { authorization: `Bearer ${token}`, "x-device-id": "test-device-0001" } : {});

function deps(o: { holds?: boolean; entitled?: boolean | { error: true }; found?: boolean; verdict?: Awaited<ReturnType<NotesDownloadDeps["recordDownload"]>> } = {}) {
  const calls: string[] = [];
  const d: NotesDownloadDeps = {
    access: {
      resolveUser: async (t) => (t === TOKEN ? { id: "user-a", email: null, isStudent: true } : null),
      hasEntitlement: async () => o.entitled ?? true,
      holdsPhone: async () => o.holds ?? true,
    },
    findNotes: async (s, v) => { calls.push(`find:${s}@${v}`); return { found: o.found ?? true }; },
    recordDownload: async (a) => { calls.push(`record:${a.packId}`); return o.verdict ?? { allowed: true, reason: null }; },
    signUrl: async (path, ttl) => { calls.push(`sign:${path}:${ttl}`); return `https://storage.example/${path}`; },
    warn: () => { calls.push("warn"); },
  };
  return { d, calls };
}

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

  it("refuses a phone the account does not live on", async () => {
    const { d, calls } = deps({ holds: false });
    const r = await handleNotesDownload("chemistry", "1.0.0", auth(TOKEN), d, PRODUCTION);
    assert.equal(r.status, 403);
    assert.equal((r.body as { reason: string }).reason, "other_phone");
    assert.deepEqual(calls, []);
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

it("lists the newest version by number, not by text", () => {
  const rows = ["1.9.0", "1.10.0"].map((version) => ({ subject_slug: "chemistry", version }));
  assert.deepEqual(latestNotes(rows).map((r) => r.version), ["1.10.0"]);
});
