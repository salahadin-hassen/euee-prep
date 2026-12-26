/**
 * Release candidates (lib/content-pipeline/release-candidate.ts): built with
 * the studio's exporter, reproducible, and never marked distributable while
 * rights are unverified.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { MemoryProvider } from "../lib/content-source/memory-provider.ts";
import { loadSnapshot } from "../lib/content-source/snapshot.ts";
import { computeChecksum } from "../lib/checksum.ts";
import { createPackZip, CONTENT_PACK_FILENAME } from "../lib/export-pack.ts";
import { packContentFingerprint, readPackZip } from "../lib/pack-versioning.ts";
import { buildReleasePaper, packImageIds, releaseManifest, releaseReport } from "../lib/content-pipeline/release-candidate.ts";
import { COMMIT_1, REPOSITORY, buildRepo, png, question, type RepoOptions } from "./fixtures/content-repo.ts";

const AT = "2026-12-22T16:00:30.000Z";

async function snapshot(options: RepoOptions = {}) {
  const p = new MemoryProvider();
  p.addCommit(COMMIT_1, buildRepo(options));
  return loadSnapshot(p, REPOSITORY, COMMIT_1);
}

describe("release candidates", () => {
  it("builds the app's v3 pack: positional ids, answers by index, figures by question", async () => {
    const built = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT });
    assert.equal(built.result.status, "built");
    const pack = built.pack!;
    assert.equal(pack.schema_version, "3");
    assert.equal(pack.pack_id, "physics-2016-natural_science");
    assert.equal(pack.pack_version, "1.0.0");
    assert.equal(pack.generated_at, AT);
    const qs = pack.questions as { id: string; number: number; correct_choice_index: number; image?: string; source_page?: number }[];
    assert.deepEqual(qs.map((q) => q.id), ["physics-2016-natural_science-q1", "physics-2016-natural_science-q2", "physics-2016-natural_science-q3"]);
    assert.deepEqual(qs.map((q) => q.number), [1, 2, 3]);
    assert.deepEqual(qs.map((q) => q.correct_choice_index), [1, 2, 3]);
    assert.deepEqual(packImageIds(pack), ["physics-2016-natural_science-q2"]);
    assert.match(qs[1].image!, /^data:image\/png;base64,/);
    // Only the fields the app knows: no provenance or source keys leak into the pack.
    assert.deepEqual(Object.keys(pack).sort(), ["checksum", "generated_at", "minimum_app_version", "pack_id", "pack_version", "paper", "questions", "schema_version", "stream", "subject"]);
    for (const q of qs) for (const k of Object.keys(q)) assert.ok(["id", "number", "prompt", "choices", "correct_choice_index", "explanation", "source_page", "image"].includes(k), k);
    const { checksum, ...unsigned } = pack;
    assert.equal(computeChecksum(unsigned), checksum);
  });

  it("the ZIP holds exactly the pack the app reads", async () => {
    const built = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT });
    assert.deepEqual(await readPackZip(built.zipBytes!, CONTENT_PACK_FILENAME), built.pack);
  });

  it("is reproducible: the same commit gives the same bytes", async () => {
    const a = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT });
    await new Promise((r) => setTimeout(r, 1100)); // a different wall-clock second
    const b = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT });
    assert.deepEqual(Buffer.from(a.zipBytes!), Buffer.from(b.zipBytes!));
    assert.equal(a.result.zip!.sha256, b.result.zip!.sha256);
  });

  it("the default ZIP (manual publish) is unchanged: no date means now", async () => {
    const pack = { schema_version: "3", pack_id: "x" };
    const fixed = await createPackZip(pack, new Date(AT));
    const now = await createPackZip(pack);
    assert.deepEqual(await readPackZip(now, CONTENT_PACK_FILENAME), pack);
    assert.notDeepEqual(Buffer.from(fixed), Buffer.from(now));
  });

  it("keeps the published version when the content is the same, and bumps it when not", async () => {
    const first = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT });
    const fp = first.result.content_fingerprint!;
    const same = await buildReleasePaper(await snapshot(), "2016/physics", {
      generatedAt: AT, published: new Map([["physics-2016-natural_science", { pack_version: "1.0.0", fingerprint: fp, image_ids: packImageIds(first.pack!) }]]),
    });
    assert.equal(same.result.pack_version, "1.0.0");
    assert.equal(same.result.published!.same_content, true);
    const changed = await buildReleasePaper(await snapshot({ questions: [question(1), question(2, { explanation: "Corrected." }), question(3)] }), "2016/physics", {
      generatedAt: AT, published: new Map([["physics-2016-natural_science", { pack_version: "1.0.0", fingerprint: fp, image_ids: packImageIds(first.pack!) }]]),
    });
    assert.equal(changed.result.pack_version, "1.0.1");
    assert.equal(changed.result.published!.same_content, false);
    assert.equal(packContentFingerprint(changed.pack!) === fp, false);
  });

  it("reports figures a candidate would lose or add against the published pack", async () => {
    const built = await buildReleasePaper(await snapshot({ figures: { "q03.png": png(3) } }), "2016/physics", {
      generatedAt: AT, published: new Map([["physics-2016-natural_science", { pack_version: "1.0.0", fingerprint: "f".repeat(64), image_ids: ["physics-2016-natural_science-q2"] }]]),
    });
    assert.deepEqual(built.result.published!.figures_lost, ["physics-2016-natural_science-q2"]);
    assert.deepEqual(built.result.published!.figures_added, ["physics-2016-natural_science-q3"]);
  });

  it("skips a paper with quality errors and a paper whose pack ID collides", async () => {
    const bad = await buildReleasePaper(await snapshot({ questions: [question(1, { correct_choice_index: null })], figures: {} }), "2016/physics", { generatedAt: AT });
    assert.equal(bad.result.status, "skipped");
    assert.equal(bad.result.skip_reason, "quality errors");
    assert.equal(bad.zipBytes, null);
    const collide = await buildReleasePaper(await snapshot({ catalog: { pack_id_collision: "physics-2016-natural_science" } }), "2016/physics", { generatedAt: AT });
    assert.match(collide.result.skip_reason!, /collides/);
    const taken = await buildReleasePaper(await snapshot(), "2016/physics", { generatedAt: AT, takenPackIds: new Set(["physics-2016-natural_science"]) });
    assert.match(taken.result.skip_reason!, /already used/);
  });

  it("is never distribution-eligible while rights are unverified, and says so", async () => {
    const snap = await snapshot();
    const built = await buildReleasePaper(snap, "2016/physics", { generatedAt: AT });
    assert.equal(built.result.distribution.eligible, false);
    const m = releaseManifest(snap, AT, [built.result], { app_commit: null, app_tree_clean: null, exporter: "x" }, true);
    assert.equal(m.distribution_eligible, false);
    assert.equal(m.review_basis, "source_only");
    assert.equal(m.totals.questions_built, 3);
    const report = releaseReport(m);
    assert.match(report, /Distribution eligible: no/);
    assert.match(report, /not published and must not be distributed/);
    assert.doesNotMatch(report, /Placeholder question/, "the report carries no question text");
  });
});
