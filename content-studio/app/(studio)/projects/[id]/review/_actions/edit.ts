"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { createClient } from "@/lib/supabase/server";

export type EditState = {
  error: string | null;
  /** Changes with every save, so the form can tell a new save from an old one. */
  savedAt: number | null;
};

export async function editQuestion(_prev: EditState, formData: FormData): Promise<EditState> {
  assertStudioWritable();
  const failed = (error: string): EditState => ({ error, savedAt: null });
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return failed("You must be signed in.");

  const questionId = String(formData.get("question_id") ?? "");
  const updatedAt = String(formData.get("updated_at") ?? "");
  if (!questionId || !updatedAt) return failed("This form is out of date. Reload the page.");

  const { error } = await supabase.rpc("edit_question", {
    p_question_id: questionId,
    p_question_text: String(formData.get("question_text") ?? "").trim(),
    p_choices: formData.getAll("choice").map((c) => String(c).trim()),
    // The answer is chosen in the review form, after the edit.
    p_correct_answer: "",
    // Blank keeps the draft: the explanation has its own box in the review form.
    p_explanation: "",
    p_expected_updated_at: updatedAt,
  });
  if (error) return failed(`Not saved: ${error.message}`);
  return { error: null, savedAt: Date.now() };
}
