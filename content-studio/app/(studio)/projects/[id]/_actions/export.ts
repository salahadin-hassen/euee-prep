"use server";

import { createClient } from "@/lib/supabase/server";
import { requireAdmin } from "@/lib/auth/staff";
import {
  assertProjectReady,
  buildContentPack,
  createPackZip,
  packZipFilename,
  type ExportProject,
  type ExportQuestion,
} from "@/lib/export-pack";
import { loadQuestionImages } from "@/lib/question-images";

export async function exportContentPack(formData: FormData): Promise<{ error: string | null; filename: string | null; blob: Blob | null }> {
  const projectId = formData.get("project_id") as string;
  if (!projectId) return { error: "Missing project ID.", filename: null, blob: null };

  const supabase = await createClient();
  const admin = await requireAdmin(supabase, "export");
  if (admin.error) return { error: admin.error, filename: null, blob: null };

  const { data: project, error: projectError } = await supabase
    .from("projects")
    // "*" keeps exam_round, which is part of a re-sit's pack id.
    .select("*")
    .eq("id", projectId)
    .single();

  if (projectError || !project) return { error: "Paper not found.", filename: null, blob: null };
  const typed = project as ExportProject;

  try {
    assertProjectReady(typed);
  } catch (e) {
    return { error: (e as Error).message, filename: null, blob: null };
  }

  const { data: questions, error: questionsError } = await supabase
    .from("questions")
    .select("id, order_index, question_text, choices, correct_answer, explanation, explanation_draft, source_pdf_page, image_path, status, verified_by, verified_at")
    .eq("project_id", projectId)
    .order("order_index", { ascending: true });

  if (questionsError) return { error: `Failed to fetch questions: ${questionsError.message}`, filename: null, blob: null };

  const typedQuestions = (questions ?? []) as unknown as ExportQuestion[];

  let pack: Record<string, unknown>;
  let filename: string;
  try {
    const images = await loadQuestionImages(supabase, typedQuestions);
    pack = buildContentPack(typed, typedQuestions, undefined, images);
    filename = packZipFilename(typed);
  } catch (e) {
    return { error: (e as Error).message, filename: null, blob: null };
  }

  const zip = await createPackZip(pack);
  return { error: null, filename, blob: new Blob([new Uint8Array(zip)], { type: "application/zip" }) };
}
