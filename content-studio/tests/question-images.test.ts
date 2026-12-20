import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { buildContentPack, type ExportQuestion } from "../lib/export-pack.ts";
import { loadQuestionImages } from "../lib/question-images.ts";
import { SAMPLE_GENERATED_AT, sampleProject, sampleQuestions } from "./fixtures/export-sample.ts";

const withImage: ExportQuestion[] = [
  { ...sampleQuestions[0], image_path: "p/q/figure.png" },
  ...sampleQuestions.slice(1),
];

function storage(result: { data: Blob | null; error: Error | null }) {
  return { storage: { from: () => ({ download: async () => result }) } } as never;
}

describe("question images", () => {
  it("embeds the stored image in the exported question", async () => {
    const images = await loadQuestionImages(
      storage({ data: new Blob([new Uint8Array([1, 2, 3])]), error: null }),
      withImage,
    );
    const pack = buildContentPack(sampleProject, withImage, SAMPLE_GENERATED_AT, images);
    const questions = pack.questions as Array<{ image?: string }>;
    assert.equal(questions[0].image, "data:image/png;base64,AQID");
    assert.ok(!("image" in questions[1]));
  });

  it("refuses to export when an image is missing", async () => {
    await assert.rejects(
      loadQuestionImages(storage({ data: null, error: new Error("gone") }), withImage),
      /Question 1 image could not be loaded/,
    );
    assert.throws(() => buildContentPack(sampleProject, withImage), /image could not be loaded/);
  });
});
