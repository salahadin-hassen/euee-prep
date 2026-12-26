/** What an administrator may publish as a subject's notes (lib/notes-upload.ts). */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import JSZip from "jszip";
import { publishNotes, readNotesZip } from "../lib/notes-upload.ts";

async function zip(doc: unknown, name = "notes.json"): Promise<Uint8Array> {
  return new JSZip().file(name, JSON.stringify(doc)).generateAsync({ type: "uint8array" });
}
const UNIT = { unit: 1, title: "Acids", sections: [{ title: "One", blocks: [{ text: "x" }] }] };
const doc = (o: Record<string, unknown> = {}) =>
  ({ format: 1, subject: "chemistry", version: "1.0.0", grades: [{ grade: 12, units: [UNIT] }], ...o });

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
    const r = await publishNotes(s, await zip(doc({ version: "1.10.0" })));
    assert.ok("published" in r && r.published.unit_count === 1);
    assert.deepEqual(s.calls, ["upload:published-papers/notes/chemistry/1.10.0.zip", "insert:1.10.0"]);
  });

  it("never replaces a version students may have", async () => {
    for (const version of ["1.0.0", "0.9.0"]) {
      const s = studio(["1.0.0"]);
      assert.ok("error" in (await publishNotes(s, await zip(doc({ version })))));
      assert.deepEqual(s.calls, []);
    }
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
});
