import { test } from "node:test";
import assert from "node:assert/strict";
import JSZip from "jszip";
import {
  comparePackVersions,
  latestPackVersion,
  latestPerPack,
  nextPackVersion,
  packContentFingerprint,
  readPackZip,
} from "../lib/pack-versioning.ts";

const pack = (over: Record<string, unknown> = {}) => ({
  schema_version: "3",
  pack_id: "biology-2017-natural",
  pack_version: "1.0.0",
  generated_at: "2026-01-01T00:00:00Z",
  checksum: "abc",
  questions: [{ id: "biology-2017-natural-q1", prompt: "p", choices: ["a", "b"] }],
  ...over,
});

test("versions compare numerically, not as text", () => {
  assert.ok(comparePackVersions("1.0.10", "1.0.9") > 0);
  assert.equal(latestPackVersion(["1.0.2", "1.0.10", "1.0.9"]), "1.0.10");
  assert.equal(latestPackVersion([]), null);
  assert.throws(() => comparePackVersions("1.0", "1.0.0"), /Invalid pack version/);
});

test("the fingerprint ignores build time, version and checksum", () => {
  const a = packContentFingerprint(pack());
  assert.equal(
    a,
    packContentFingerprint(pack({ generated_at: "2027-01-01T00:00:00Z", pack_version: "1.0.4", checksum: "zzz" })),
  );
  assert.notEqual(
    a,
    packContentFingerprint(pack({ questions: [{ id: "biology-2017-natural-q1", prompt: "edited", choices: ["a", "b"] }] })),
  );
});

test("the fingerprint does not depend on key order", () => {
  const { questions, ...rest } = pack();
  assert.equal(packContentFingerprint({ questions, ...rest }), packContentFingerprint(pack()));
});

test("first publish is 1.0.0, changes bump the patch, no change keeps the version", () => {
  assert.deepEqual(nextPackVersion(null, "f"), { version: "1.0.0", unchanged: false });
  assert.deepEqual(nextPackVersion({ version: "1.0.3", fingerprint: "f" }, "f"), { version: "1.0.3", unchanged: true });
  assert.deepEqual(nextPackVersion({ version: "1.0.3", fingerprint: "f" }, "g"), { version: "1.0.4", unchanged: false });
  assert.deepEqual(nextPackVersion({ version: "1.0.3", fingerprint: null }, "f"), { version: "1.0.4", unchanged: false });
});

test("a published ZIP reads back to the same fingerprint", async () => {
  const zip = new JSZip();
  zip.file("content-pack.json", JSON.stringify(pack()));
  const bytes = await zip.generateAsync({ type: "uint8array" });
  const read = await readPackZip(bytes, "content-pack.json");
  assert.equal(packContentFingerprint(read), packContentFingerprint(pack()));
  await assert.rejects(readPackZip(bytes, "other.json"), /has no other.json/);
});

test("the catalog keeps only the newest version of each pack", () => {
  const rows = [
    { pack_id: "a", pack_version: "1.0.0" },
    { pack_id: "b", pack_version: "1.0.0" },
    { pack_id: "a", pack_version: "1.0.10" },
    { pack_id: "a", pack_version: "1.0.2" },
  ];
  assert.deepEqual(latestPerPack(rows), [rows[1], rows[2]]);
});

import { packIdCollisions, packIdFor, type ExportProject } from "../lib/export-pack.ts";

const project = (over: Partial<ExportProject> = {}): ExportProject => ({
  id: "p1",
  title: "Biology 2017",
  exam_year: 2017,
  subject: "Biology",
  stream: "natural_science",
  status: "approved",
  ...over,
});

test("the main sitting keeps the legacy pack id; re-sits get a suffix", () => {
  assert.equal(packIdFor(project()), "biology-2017-natural_science");
  assert.equal(packIdFor(project({ exam_round: 1 })), "biology-2017-natural_science");
  assert.equal(packIdFor(project({ exam_round: 2 })), "biology-2017-natural_science-r2");
  assert.throws(() => packIdFor(project({ exam_round: 0 })), /Invalid exam round/);
});

test("two papers with the same identity are caught before publishing", () => {
  const others = [
    project(),
    project({ id: "p2", title: "Biology 2017 copy" }),
    project({ id: "p3", exam_round: 2 }),
    project({ id: "p4", stream: "social_science" }),
    project({ id: "p5", subject: "Chemistry" }),
  ];
  assert.deepEqual(packIdCollisions(project(), others).map((p) => p.id), ["p2"]);
});
