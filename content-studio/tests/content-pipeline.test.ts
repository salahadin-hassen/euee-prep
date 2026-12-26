/**
 * Quality gates and the rights gate (lib/content-pipeline).
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { MemoryProvider } from "../lib/content-source/memory-provider.ts";
import { loadSnapshot } from "../lib/content-source/snapshot.ts";
import { loadSourcePaper } from "../lib/content-source/paper.ts";
import { checkSourcePaper } from "../lib/content-pipeline/quality.ts";
import { distributionEligibility } from "../lib/content-pipeline/rights.ts";
import { COMMIT_1, REPOSITORY, buildRepo, png, question, type RepoOptions } from "./fixtures/content-repo.ts";

async function paperFrom(options: RepoOptions = {}) {
  const p = new MemoryProvider();
  p.addCommit(COMMIT_1, buildRepo(options));
  return loadSourcePaper(await loadSnapshot(p, REPOSITORY, COMMIT_1), "2016/physics");
}

async function issues(options: RepoOptions = {}) {
  const r = checkSourcePaper(await paperFrom(options));
  return { errors: r.errors.map((i) => i.code), warnings: r.warnings.map((i) => i.code), report: r };
}

describe("quality gates", () => {
  it("a well-formed paper has no errors (only the standing unverified-origin warning)", async () => {
    const { errors, warnings } = await issues();
    assert.deepEqual(errors, []);
    assert.deepEqual(warnings, ["origin_unverified"]);
  });

  const errorCases: [string, RepoOptions, string][] = [
    ["duplicate question numbers", { questions: [question(1), question(2), question(2)] }, "duplicate_id"],
    ["numbers out of order", { questions: [question(2), question(1)] }, "numbering_order"],
    ["three choices", { questions: [question(1, { choices: ["a", "b", "c"] })] }, "bad_choices"],
    ["identical choices", { questions: [question(1, { choices: ["a", "a", "b", "c"] })] }, "bad_choices"],
    ["no answer", { questions: [question(1, { correct_choice_index: null })] }, "missing_answer"],
    ["answer out of range", { questions: [question(1, { correct_choice_index: 4 })] }, "bad_answer"],
    ["no explanation", { questions: [question(1, { explanation: " " })] }, "missing_explanation"],
    ["empty prompt", { questions: [question(1, { prompt: "" })] }, "empty_prompt"],
    ["a new field", { questions: [question(1, { id: "q1" })] }, "unknown_field"],
    ["a figure for no question", { figures: { "q09.png": png(9) } }, "orphan_figure"],
    ["a figure that is not a PNG", { figures: { "q02.png": new TextEncoder().encode("%" + "PDF-1.4") } }, "bad_figure"],
    ["wrong stream in the catalog", { catalog: { stream: "social_science" } }, "metadata_mismatch"],
    ["wrong pack id", { catalog: { pack_id: "physics-2016-social_science" } }, "metadata_mismatch"],
    ["wrong question count", { catalog: { question_count: 99 } }, "metadata_mismatch"],
    ["wrong figure list", { catalog: { figures: [1] } }, "metadata_mismatch"],
    ["no provenance", { provenance: null }, "missing_provenance"],
    ["no rights basis", { provenance: { rights_basis: "" } }, "missing_provenance"],
    ["a scan said to be in Git", { provenance: { source_scans: [{ file: "x.pdf", sha256: "a".repeat(64), size_bytes: 1, held_in_git: true }] } }, "provenance_scan"],
  ];
  for (const [name, options, code] of errorCases) {
    it(`blocks: ${name}`, async () => {
      const { errors } = await issues(options);
      assert.ok(errors.includes(code), `expected ${code}, got ${errors.join(", ")}`);
    });
  }

  const warningCases: [string, RepoOptions, string][] = [
    ["a gap in the numbering", { questions: [question(1), question(3)], figures: {} }, "numbering_gap"],
    ["a non-standard figure name", { figures: { "q2.png": png(2) } }, "figure_name"],
    ["a withheld figure", { questions: [question(1), question(2)], figures: {}, catalog: { figures_withheld: [2] } }, "figure_withheld"],
    ["a question that mentions a diagram but has none", { questions: [question(1, { prompt: "Which part of the diagram is the root?" })], figures: {} }, "possible_missing_figure"],
    ["the same question twice", { questions: [question(1), question(2, { prompt: question(1).prompt, choices: question(1).choices })], figures: {} }, "duplicate_question"],
    ["nearly the same question", {
      questions: [
        question(1, { prompt: "Which of the following imaginary statements about the placeholder topic is correct when the placeholder conditions described in the long imaginary setup are all held fixed?", choices: ["one", "two", "three", "four"] }),
        question(2, { prompt: "Which of the following imaginary statements about the placeholder topic is correct when the placeholder conditions described in the long imaginary setup are all held constant?", choices: ["one", "two", "three", "four"] }),
      ], figures: {},
    }, "similar_questions"],
    ["a choice that refers to later options", { questions: [question(1, { choices: ["Both C and D", "x", "y", "z"] })], figures: {} }, "option_reference"],
    ["'none of the above' not last", { questions: [question(1, { choices: ["None of the above", "x", "y", "z"] })], figures: {} }, "option_reference"],
    ["choices that differ only in case", { questions: [question(1, { choices: ["Water", "water", "y", "z"] })], figures: {} }, "similar_choices"],
    ["a pack id shared with another paper", { catalog: { pack_id_collision: "2018/english-natural" } }, "pack_id_collision"],
  ];
  for (const [name, options, code] of warningCases) {
    it(`flags: ${name}`, async () => {
      const { warnings } = await issues(options);
      assert.ok(warnings.includes(code), `expected ${code}, got ${warnings.join(", ")}`);
    });
  }

  it("math choices that differ by a sign are not flagged", async () => {
    const { warnings } = await issues({ questions: [question(1, { choices: ["2x + 1", "2x - 1", "x", "-x"] })], figures: {} });
    assert.ok(!warnings.includes("similar_choices"));
  });

  it("shared reading passages do not make questions 'similar'", async () => {
    const passage = "A long placeholder passage about nothing in particular, repeated for every question of the reading section.";
    const { warnings } = await issues({
      questions: [question(1, { prompt: `${passage}\n\nWhat is the main idea?` }), question(2, { prompt: `${passage}\n\nWhich word means happy?` })],
      figures: {},
    });
    assert.ok(!warnings.includes("similar_questions"));
  });
});

describe("rights gate", () => {
  it("unverified rights block distribution, whatever the technical result", () => {
    const e = distributionEligibility("public_exam_unverified");
    assert.equal(e.eligible, false);
    assert.match(e.reason, /public_exam_unverified/);
  });
  it("a documented, unrevoked exception allows it", () => {
    assert.equal(distributionEligibility("public_exam_unverified", { id: "e1", document_reference: "Legal opinion, ref 2026-12", revoked_at: null }).eligible, true);
    assert.equal(distributionEligibility("public_exam_unverified", { id: "e1", document_reference: "Legal opinion, ref 2026-12", revoked_at: "2026-12-30" }).eligible, false);
    assert.equal(distributionEligibility("public_exam_unverified", { id: "e1", document_reference: "short", revoked_at: null }).eligible, false);
  });
  it("own work, licensed or permitted content is allowed; no basis is blocked", () => {
    for (const b of ["own_work", "licensed", "permission_granted"]) assert.equal(distributionEligibility(b).eligible, true);
    assert.equal(distributionEligibility(null).eligible, false);
    assert.equal(distributionEligibility("unknown_basis").eligible, false);
  });
});
