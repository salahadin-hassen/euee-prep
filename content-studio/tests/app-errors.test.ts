/** Crash reports from the app (lib/app-errors.ts) and hidden content (lib/hidden-content.ts). */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { handleAppError, type AppErrorReport } from "../lib/app-errors.ts";
import { hiddenContent } from "../lib/hidden-content.ts";
import { supabaseFindNotes } from "../lib/notes.ts";
import { supabaseDownloadDeps } from "../lib/paper-download.ts";

const ENV = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };
const REPORT = { kind: "StateError", frames: ["core/home_screen.dart:12"], app_version: "1.0.0", os: "android", fatal: false };

describe("app error reports", () => {
  const send = async (body: unknown, env: Record<string, string> = ENV, outcome: string | { error: true } = "recorded") => {
    const got: AppErrorReport[] = [];
    const r = await handleAppError(new Headers({ "x-forwarded-for": "196.188.1.1" }), body, { record: async (x) => { got.push(x); return outcome; } }, env);
    return { status: r.status, got };
  };
  it("keeps the place in our code, and only a keyed hash of the network", async () => {
    const { status, got } = await send(REPORT);
    assert.equal(status, 200);
    assert.equal(got[0].place, "core/home_screen.dart:12");
    assert.match(got[0].clientHash, /^[0-9a-f]{32}$/);
  });
  it("refuses anything that could carry text about a student", async () => {
    for (const bad of [null, {}, { ...REPORT, kind: "Error: student@mail.com" }, { ...REPORT, frames: ["Question 12 is wrong"] }, { ...REPORT, frames: "x.dart:1" },
      { ...REPORT, frames: Array(7).fill("a.dart:1") }, { ...REPORT, app_version: "1.0" }, { ...REPORT, os: "TECNO KJ7" }, { ...REPORT, fatal: "yes" }]) {
      const { status, got } = await send(bad);
      assert.equal(status, 400, JSON.stringify(bad));
      assert.equal(got.length, 0);
    }
  });
  it("previews record nothing; limits and database errors are said", async () => {
    assert.deepEqual(await send(REPORT, { VERCEL_ENV: "preview" }), { status: 403, got: [] });
    assert.equal((await send(REPORT, ENV, "limited")).status, 429);
    assert.equal((await send(REPORT, ENV, { error: true })).status, 502);
  });
});

/** Enough of a Supabase client: every paper and note exists; `hidden` is content_hidden. */
function db(hidden: string[], error: { code: string } | null = null) {
  const found = { eq: () => found, maybeSingle: async () => ({ data: { size_bytes: 1234 }, error: null }) };
  return { from: (t: string) => ({ select: () => (t === "content_hidden" ? Promise.resolve({ data: hidden.map((content_id) => ({ content_id })), error }) : found) }) };
}

describe("hidden papers and notes", () => {
  it("cannot be downloaded, even with a link kept from before", async () => {
    const s = db(["physics-2016", "notes-chemistry"]);
    assert.deepEqual(await supabaseDownloadDeps(s).findPaper("physics-2016", "1.0.0"), { found: false });
    assert.deepEqual(await supabaseDownloadDeps(s).findPaper("maths-2016", "1.0.0"), { found: true, sizeBytes: 1234 });
    assert.deepEqual(await supabaseFindNotes(s)("chemistry", "1.0.0"), { found: false });
    assert.deepEqual(await supabaseFindNotes(s)("physics", "1.0.0"), { found: true, sizeBytes: 1234 });
  });
  it("an unreadable list stops the download; a database without the table hides nothing", async () => {
    assert.equal(await hiddenContent(db([], { code: "08006" })), null);
    assert.deepEqual(await supabaseDownloadDeps(db([], { code: "08006" })).findPaper("maths-2016", "1.0.0"), { found: false, error: true });
    assert.equal((await hiddenContent(db([], { code: "PGRST205" })))?.size, 0);
  });
});
