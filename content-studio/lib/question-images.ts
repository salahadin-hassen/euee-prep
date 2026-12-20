import type { SupabaseClient } from "@supabase/supabase-js";
import type { ExportQuestion } from "./export-pack.ts";

const MIME_BY_EXTENSION: Record<string, string> = {
  png: "image/png",
  jpg: "image/jpeg",
  webp: "image/webp",
  gif: "image/gif",
};

/** Downloads every question image and returns them as data URIs by question id. */
export async function loadQuestionImages(
  supabase: Pick<SupabaseClient, "storage">,
  questions: ExportQuestion[],
): Promise<Map<string, string>> {
  const images = new Map<string, string>();
  await Promise.all(
    questions.map(async (question) => {
      const path = question.image_path;
      if (!path) return;
      const label = `Question ${question.order_index + 1} image`;
      const mime = MIME_BY_EXTENSION[path.split(".").pop() ?? ""];
      if (!mime) throw new Error(`${label} has an unsupported type.`);
      const { data, error } = await supabase.storage.from("question-images").download(path);
      if (error || !data) throw new Error(`${label} could not be loaded.`);
      const base64 = Buffer.from(await data.arrayBuffer()).toString("base64");
      images.set(question.id, `data:${mime};base64,${base64}`);
    }),
  );
  return images;
}
