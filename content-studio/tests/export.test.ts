import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import JSZip from "jszip";
import {
  assertProjectReady,
  buildContentPack,
  createPackZip,
  normalizeStream,
  packZipFilename,
  type ExportProject,
  type ExportQuestion,
} from "../lib/export-pack.ts";
import { computeChecksum } from "../lib/checksum.ts";
import {
  SAMPLE_GENERATED_AT,
  sampleProject,
  sampleQuestions,
} from "./fixtures/export-sample.ts";

describe("what the app would refuse is refused here", () => {
  const build = (change: Partial<ExportQuestion>, round?: number) =>
    buildContentPack({ ...sampleProject, exam_round: round }, sampleQuestions.map((q, i) => (i === 1 ? { ...q, ...change } : q)));
  const choices = sampleQuestions[1].choices;

  for (const [what, change, message] of [
    ["a blank choice", { choices: [...choices.slice(0, 3), " "] }, /Question 2 has an empty choice/],
    ["a repeated choice", { choices: [...choices.slice(0, 3), ` ${choices[0]}`] }, /Question 2 has two choices that are the same/],
    ["a single choice", { choices: [choices[0]] }, /Question 2 needs at least two choices/],
    ["a blank question", { question_text: "  " }, /Question 2 has no question text/],
    ["an explanation nobody reviewed", { explanation: "", explanation_draft: "A guess." }, /Question 2 has an explanation nobody has reviewed/],
  ] as const) {
    it(`refuses ${what}`, () => assert.throws(() => build(change as Partial<ExportQuestion>), message));
  }

  it("allows a question with no explanation at all, and never exports a draft", () => {
    const pack = build({ explanation: "", explanation_draft: null });
    assert.equal((pack.questions as { explanation: string }[])[1].explanation, "");
    const third = sampleQuestions[2];
    assert.ok(third.explanation_draft);
    assert.ok(!JSON.stringify(buildContentPack(sampleProject, sampleQuestions)).includes(third.explanation_draft!));
  });

  it("a re-sit keeps its own id and file name", () => {
    assert.equal(build({}, 2).pack_id, "biology-2018-natural_science-r2");
    assert.equal(packZipFilename({ ...sampleProject, exam_round: 2 }), "biology_2018_natural_science_r2.zip");
    assert.equal(packZipFilename(sampleProject), "biology_2018_natural_science.zip");
  });

  it("includes pack_version", () => {
    assert.equal(buildContentPack(sampleProject, sampleQuestions).pack_version, "1.0.0");
    assert.equal(
      buildContentPack(sampleProject, sampleQuestions, undefined, undefined, "1.0.4").pack_version,
      "1.0.4",
    );
    assert.throws(
      () => buildContentPack(sampleProject, sampleQuestions, undefined, undefined, "v2"),
      /Invalid pack version/,
    );
  });

});

describe("export content pack — behavioral", () => {
  const build = (project: ExportProject, questions: ExportQuestion[] = sampleQuestions) =>
    buildContentPack(project, questions, SAMPLE_GENERATED_AT);

  it("exports a real natural_science project", () => {
    const pack = build(sampleProject);
    assert.equal(pack.stream, "natural_science");
    assert.equal(pack.pack_id, "biology-2018-natural_science");
    assert.equal(packZipFilename(sampleProject), "biology_2018_natural_science.zip");
  });

  it("exports a real social_science project", () => {
    const project: ExportProject = { ...sampleProject, stream: "social_science" };
    const pack = build(project);
    assert.equal(pack.stream, "social_science");
    assert.equal(pack.pack_id, "biology-2018-social_science");
    assert.equal(packZipFilename(project), "biology_2018_social_science.zip");
  });

  it("rejects unknown stream values instead of normalizing them", () => {
    assert.throws(() => normalizeStream("Natural Science"), /Unknown stream/);
    assert.throws(() => normalizeStream("engineering"), /Unknown stream/);
    assert.throws(() => normalizeStream(""), /Unknown stream/);
    assert.throws(
      () => build({ ...sampleProject, stream: "Natural Science" }),
      /Unknown stream/,
    );
    assert.throws(
      () => assertProjectReady({ ...sampleProject, stream: "Natural Science" }),
      /Unknown stream/,
    );
  });

  it("exports a pack that conforms to the v3 schema", () => {
    const pack = build(sampleProject);

    assert.equal(pack.schema_version, "3");
    assert.equal(pack.pack_version, "1.0.0");
    assert.equal(pack.minimum_app_version, "1.0.0");
    assert.equal(pack.generated_at, SAMPLE_GENERATED_AT);
    assert.equal(pack.stream, "natural_science");
    assert.deepEqual(pack.subject, { slug: "biology", title: "Biology" });
    assert.deepEqual(pack.paper, {
      year: 2018,
      title: "2018 Natural Science — Biology",
      question_count: sampleQuestions.length,
    });

    const questions = pack.questions as Record<string, unknown>[];
    assert.equal(questions.length, sampleQuestions.length);
    questions.forEach((q, index) => {
      assert.equal(q.id, `biology-2018-natural_science-q${index + 1}`);
      assert.equal(q.number, index + 1);
      assert.equal(typeof q.prompt, "string");
      assert.ok(Array.isArray(q.choices));
      assert.equal(q.choices.length, 4);
      assert.equal(typeof q.correct_choice_index, "number");
      assert.equal(
        (q.choices as string[])[q.correct_choice_index as number],
        sampleQuestions[index].correct_answer,
      );
      assert.equal(typeof q.explanation, "string");
    });

    // source_page is only present when the row has a page.
    const exported = questions.map((q) => "source_page" in q);
    assert.deepEqual(exported, [true, true, false, true]);

    assert.equal(
      (questions[2] as Record<string, unknown>).explanation,
      "A typical animal cell is ≈ 10–20 µm across.",
    );
  });

  it("keeps database-only and AI fields out of the pack", () => {
    const pack = build(sampleProject);
    const serialized = JSON.stringify(pack);
    for (const forbidden of [
      "verified_by",
      "verified_at",
      "correct_answer",
      "ai_predicted",
      "ai_confidence",
      "ai_reasoning",
      "explanation_draft",
      "status",
    ]) {
      assert.ok(
        !serialized.includes(forbidden),
        `pack must not contain "${forbidden}"`,
      );
    }
  });

  it("computes a checksum that matches the shared FNV-1a contract", () => {
    const pack = build(sampleProject);
    const checksum = pack.checksum as string;
    assert.match(checksum, /^fnv1a64:[0-9a-f]{16}$/);
    assert.equal(
      checksum,
      computeChecksum(pack),
      "declared checksum must equal the recomputed checksum",
    );
    // The checksum must not depend on the checksum field itself.
    const tampered = { ...pack, checksum: "fnv1a64:0000000000000000" };
    assert.equal(computeChecksum(tampered), checksum);
  });

  it("rejects an unapproved project", () => {
    assert.throws(
      () => build({ ...sampleProject, status: "in_review" }),
      /approved before export/,
    );
  });

  it("rejects questions that are not verified", () => {
    const questions = sampleQuestions.map((q, i) =>
      i === 1 ? { ...q, status: "unverified" } : q,
    );
    assert.throws(() => build(sampleProject, questions), /not verified/);
  });

  it("rejects questions missing verification metadata", () => {
    const questions = sampleQuestions.map((q, i) =>
      i === 0 ? { ...q, verified_at: null } : q,
    );
    assert.throws(() => build(sampleProject, questions), /verification metadata/);
  });

  it("rejects duplicate question IDs", () => {
    const questions = [...sampleQuestions, { ...sampleQuestions[0] }];
    assert.throws(() => build(sampleProject, questions), /Duplicate question ID/);
  });

  it("rejects a correct answer that is not one of the choices", () => {
    const questions = sampleQuestions.map((q, i) =>
      i === 0 ? { ...q, correct_answer: "Not a choice" } : q,
    );
    assert.throws(() => build(sampleProject, questions), /not one of its choices/);
  });

  it("rejects an empty question list", () => {
    assert.throws(() => build(sampleProject, []), /No questions found/);
  });

  it("packs exactly one content-pack.json into the ZIP", async () => {
    const pack = build(sampleProject);
    const zipBytes = await createPackZip(pack);
    const zip = await JSZip.loadAsync(zipBytes);

    const names = Object.keys(zip.files).filter((name) => !zip.files[name].dir);
    assert.deepEqual(names, ["content-pack.json"]);

    const raw = await zip.file("content-pack.json")!.async("string");
    assert.deepEqual(JSON.parse(raw), pack);
  });
});

describe("export fixture parity", () => {
  const fixturePath = resolve(
    process.cwd(),
    "tests/fixtures/exported-content-pack-v3.json",
  );
  const fixture = JSON.parse(readFileSync(fixturePath, "utf8")) as Record<string, unknown>;

  it("builds the committed fixture byte-for-byte", () => {
    const pack = buildContentPack(sampleProject, sampleQuestions, SAMPLE_GENERATED_AT);
    assert.deepEqual(pack, fixture);
  });

  it("fixture carries a checksum that verifies in TypeScript", () => {
    assert.equal(computeChecksum(fixture), fixture.checksum);
  });
});

describe("export button placement", () => {
  const pageSource = readFileSync(
    resolve(process.cwd(), "app/(studio)/projects/[id]/page.tsx"),
    "utf8",
  );

  it("only shows export button for approved papers", () => {
    assert.ok(
      pageSource.includes('status === "approved"') && pageSource.includes("ExportButton"),
      "export button must only render when status is approved",
    );
  });

  it("only shows export button for admins", () => {
    assert.ok(
      pageSource.includes("isAdmin") && pageSource.includes("ExportButton"),
      "export button must be gated behind isAdmin",
    );
  });

  it("imports ExportButton component", () => {
    assert.ok(
      pageSource.includes('import { ExportButton }'),
      "page must import ExportButton",
    );
  });
});
