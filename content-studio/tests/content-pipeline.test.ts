/**
 * Quality gates, the rights gate, the import payload and the import service
 * (lib/content-pipeline). The database side of imports, re-imports and change
 * review is tested in supabase/tests/content_source.sql.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import type { SupabaseClient } from "@supabase/supabase-js";
import { MemoryProvider } from "../lib/content-source/memory-provider.ts";
import { loadSnapshot } from "../lib/content-source/snapshot.ts";
import { loadSourcePaper } from "../lib/content-source/paper.ts";
import { checkSourcePaper } from "../lib/content-pipeline/quality.ts";
import { distributionEligibility } from "../lib/content-pipeline/rights.ts";
import { buildImportPayload } from "../lib/content-pipeline/import-payload.ts";
import { attachMissingFigures, figureObjectPath, importSourcePaper, resolveSourceChange } from "../lib/content-pipeline/import-service.ts";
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

describe("import payload", () => {
  it("keeps file order, booklet numbers, answers as given and figure hashes", async () => {
    const paper = await paperFrom({ questions: [question(7), question(2, { prompt: "Placeholder question two refers to the figure?" })], figures: { "q02.png": png(2) } });
    const payload = buildImportPayload(paper);
    assert.deepEqual(payload.questions.map((q) => [q.source_key, q.number, q.correct_choice_index]), [["2016/physics#7", 7, 3], ["2016/physics#2", 2, 2]]);
    assert.equal(payload.questions[0].figure_sha256, null);
    assert.equal(payload.questions[1].figure_sha256, paper.questions[1].figure!.sha256);
    assert.equal(payload.commit_sha, COMMIT_1);
    assert.equal(payload.paper.rights_basis, "public_exam_unverified");
    assert.equal(payload.paper.pack_id, "physics-2016-natural_science");
    assert.equal(payload.paper.question_file_sha256, paper.questionFile.sha256);
    assert.ok(JSON.stringify(payload.paper.provenance).length < 8000);
  });
});

/** Records RPC and storage calls; answers come from `rpcAnswers`. */
class FakeClient {
  calls: { fn: string; args: Record<string, unknown> }[] = [];
  uploads: { path: string; bytes: Uint8Array }[] = [];
  uploadError: ((path: string) => string | null) = () => null;
  rpcAnswers: Record<string, (args: Record<string, unknown>) => { data: unknown; error: { message: string } | null }> = {};
  tables: Record<string, Record<string, unknown>[]> = {};

  async rpc(fn: string, args: Record<string, unknown>) {
    this.calls.push({ fn, args });
    return this.rpcAnswers[fn]?.(args) ?? { data: null, error: null };
  }
  get storage() {
    return {
      from: () => ({
        upload: async (path: string, bytes: Uint8Array) => {
          const message = this.uploadError(path);
          if (message) return { error: { message } };
          this.uploads.push({ path, bytes });
          return { error: null };
        },
      }),
    };
  }
  from(table: string) {
    const rows = this.tables[table] ?? [];
    const filters: [string, unknown][] = [];
    const b = {
      select: () => b,
      eq: (k: string, v: unknown) => { filters.push([k, v]); return b; },
      single: async () => {
        const r = rows.filter((row) => filters.every(([k, v]) => row[k] === v));
        return r.length === 1 ? { data: r[0], error: null } : { data: null, error: { message: "not found" } };
      },
      then: (resolve: (v: unknown) => void) => resolve({ data: rows.filter((row) => filters.every(([k, v]) => row[k] === v)), error: null }),
    };
    return b;
  }
}

const PROJECT = "aaaaaaaa-0000-0000-0000-000000000001";
const QIDS = ["bbbbbbbb-0000-0000-0000-000000000001", "bbbbbbbb-0000-0000-0000-000000000002", "bbbbbbbb-0000-0000-0000-000000000003"];

function provider(options: RepoOptions = {}) {
  const p = new MemoryProvider();
  p.addCommit(COMMIT_1, buildRepo(options));
  return p;
}

function createdAnswer(figureSha: string | null) {
  return () => ({
    data: {
      result: "created", project_id: PROJECT, questions: [
        { source_key: "2016/physics#1", question_id: QIDS[0], figure_sha256: null },
        { source_key: "2016/physics#2", question_id: QIDS[1], figure_sha256: figureSha },
        { source_key: "2016/physics#3", question_id: QIDS[2], figure_sha256: null },
      ],
    },
    error: null,
  });
}

describe("import service", () => {
  it("a paper with errors is blocked before the database is called", async () => {
    const client = new FakeClient();
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider({ questions: [question(1, { correct_choice_index: 9 })], figures: {} }), REPOSITORY, COMMIT_1, "2016/physics");
    assert.equal(out.result, "blocked");
    assert.equal(client.calls.length, 0);
  });

  it("a first import creates the draft and attaches each figure at a deterministic path", async () => {
    const client = new FakeClient();
    const paper = await paperFrom();
    const sha = paper.questions[1].figure!.sha256;
    client.rpcAnswers.import_source_paper = createdAnswer(sha);
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider(), REPOSITORY, COMMIT_1, "2016/physics");
    assert.equal(out.result, "created");
    assert.equal(out.figuresAttached, 1);
    assert.deepEqual(client.uploads.map((u) => u.path), [figureObjectPath(PROJECT, QIDS[1], sha)]);
    const attach = client.calls.find((c) => c.fn === "set_question_image_path")!;
    assert.deepEqual(attach.args, { p_question_id: QIDS[1], p_project_id: PROJECT, p_image_path: `${PROJECT}/${QIDS[1]}/${sha}.png` });
    const call = client.calls.find((c) => c.fn === "import_source_paper")!;
    assert.equal(call.args.p_dry_run, false);
  });

  it("a dry run asks the database not to write", async () => {
    const client = new FakeClient();
    client.rpcAnswers.import_source_paper = () => ({ data: { result: "would_create" }, error: null });
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider(), REPOSITORY, COMMIT_1, "2016/physics", { dryRun: true });
    assert.equal(out.result, "would_create");
    assert.equal(client.calls[0].args.p_dry_run, true);
    assert.equal(client.uploads.length, 0);
  });

  it("a failed figure upload is reported and the rest of the import stands", async () => {
    const client = new FakeClient();
    const sha = (await paperFrom()).questions[1].figure!.sha256;
    client.rpcAnswers.import_source_paper = createdAnswer(sha);
    client.uploadError = () => "storage unavailable";
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider(), REPOSITORY, COMMIT_1, "2016/physics");
    assert.equal(out.result, "created");
    assert.equal(out.figuresAttached, 0);
    assert.match(out.figureFailures[0], /2016\/physics#2: upload failed \(storage unavailable\)/);
    assert.ok(!client.calls.some((c) => c.fn === "set_question_image_path"));
  });

  it("an object that already exists (a retried import) is reused", async () => {
    const client = new FakeClient();
    const sha = (await paperFrom()).questions[1].figure!.sha256;
    client.rpcAnswers.import_source_paper = createdAnswer(sha);
    client.uploadError = () => "The resource already exists";
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider(), REPOSITORY, COMMIT_1, "2016/physics");
    assert.equal(out.figuresAttached, 1);
  });

  it("a database refusal is reported, not hidden", async () => {
    const client = new FakeClient();
    client.rpcAnswers.import_source_paper = () => ({ data: null, error: { message: "Only admins can import papers" } });
    const out = await importSourcePaper(client as unknown as SupabaseClient, provider(), REPOSITORY, COMMIT_1, "2016/physics");
    assert.equal(out.result, "blocked");
    assert.equal(out.error, "Only admins can import papers");
  });

  it("a source outage stops the import before anything is written", async () => {
    const client = new FakeClient();
    const p = provider();
    p.fail = "unavailable";
    await assert.rejects(importSourcePaper(client as unknown as SupabaseClient, p, REPOSITORY, COMMIT_1, "2016/physics"));
    assert.equal(client.calls.length, 0);
  });

  it("attaches figures that are missing after a failed upload, checking their hash", async () => {
    const client = new FakeClient();
    const sha = (await paperFrom()).questions[1].figure!.sha256;
    client.tables.source_paper_imports = [{ project_id: PROJECT, source_repository: REPOSITORY, paper_key: "2016/physics", baseline_commit_sha: COMMIT_1 }];
    client.tables.questions = [
      { project_id: PROJECT, id: QIDS[1], source_key: "2016/physics#2", source_hashes: { figure: sha }, image_path: null },
      { project_id: PROJECT, id: QIDS[2], source_key: "2016/physics#3", source_hashes: { figure: "f".repeat(64) }, image_path: null },
      { project_id: PROJECT, id: QIDS[0], source_key: "2016/physics#1", source_hashes: { figure: null }, image_path: null },
    ];
    const out = await attachMissingFigures(client as unknown as SupabaseClient, provider(), PROJECT);
    assert.equal(out.attached, 1);
    assert.equal(out.failures.length, 1);
    assert.match(out.failures[0], /2016\/physics#3: the figure at the baseline commit does not match/);
  });

  it("accepting a figure change uploads the verified figure first", async () => {
    const client = new FakeClient();
    const sha = (await paperFrom()).questions[1].figure!.sha256;
    client.tables.source_question_changes = [{ id: "c1", kind: "figure_changed", source_key: "2016/physics#2", question_id: QIDS[1], after: { figure_sha256: sha }, run_id: "r1", import_id: "i1", status: "pending" }];
    client.tables.source_import_runs = [{ id: "r1", commit_sha: COMMIT_1 }];
    client.tables.source_paper_imports = [{ id: "i1", project_id: PROJECT, source_repository: REPOSITORY, paper_key: "2016/physics" }];
    client.rpcAnswers.resolve_source_change = () => ({ data: QIDS[1], error: null });
    await resolveSourceChange(client as unknown as SupabaseClient, provider(), "c1", true, "looks right");
    assert.equal(client.uploads.length, 1);
    const call = client.calls.find((c) => c.fn === "resolve_source_change")!;
    assert.equal(call.args.p_image_path, `${PROJECT}/${QIDS[1]}/${sha}.png`);
  });

  it("a figure change whose figure does not match its recorded hash is refused", async () => {
    const client = new FakeClient();
    client.tables.source_question_changes = [{ id: "c1", kind: "figure_changed", source_key: "2016/physics#2", question_id: QIDS[1], after: { figure_sha256: "e".repeat(64) }, run_id: "r1", import_id: "i1", status: "pending" }];
    client.tables.source_import_runs = [{ id: "r1", commit_sha: COMMIT_1 }];
    client.tables.source_paper_imports = [{ id: "i1", project_id: PROJECT, source_repository: REPOSITORY, paper_key: "2016/physics" }];
    await assert.rejects(resolveSourceChange(client as unknown as SupabaseClient, provider(), "c1", true, null), /does not match/);
    assert.equal(client.calls.length, 0);
    assert.equal(client.uploads.length, 0);
  });

  it("rejecting a change reads no source and uploads nothing", async () => {
    const client = new FakeClient();
    const p = provider();
    client.tables.source_question_changes = [{ id: "c1", kind: "figure_changed", source_key: "2016/physics#2", question_id: QIDS[1], after: { figure_sha256: "e".repeat(64) }, run_id: "r1", import_id: "i1", status: "pending" }];
    client.rpcAnswers.resolve_source_change = () => ({ data: QIDS[1], error: null });
    await resolveSourceChange(client as unknown as SupabaseClient, p, "c1", false, "keep ours");
    assert.equal(p.calls.length, 0);
    assert.equal(client.uploads.length, 0);
    assert.equal(client.calls[0].args.p_accept, false);
  });
});
