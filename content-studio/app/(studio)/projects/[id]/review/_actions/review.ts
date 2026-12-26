"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { afterHref, reviewTarget } from "@/lib/review-queue";

export type ReviewState = { error: string | null };

/** Saves the checked answer and the explanation together, then opens the next question. */
export async function reviewQuestion(_prev: ReviewState, formData: FormData): Promise<ReviewState> {
  assertStudioWritable();
  const target = reviewTarget(formData);
  if (!target) return { error: "This form is out of date. Reload the page." };
  const answer = String(formData.get("correct_answer") ?? "").trim();
  if (!answer) return { error: "Choose the correct answer first." };

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { error: "You are signed out. Sign in again in another tab, then save." };

  const { error } = await supabase.rpc("review_question", {
    p_question_id: target.questionId,
    p_correct_answer: answer,
    p_explanation: String(formData.get("explanation") ?? "").trim(),
  });
  if (error) return { error: `Not saved: ${error.message}` };

  revalidatePath(`/projects/${target.projectId}`);
  redirect(afterHref(target.projectId, target.orderIndex, target.assignmentId));
}

/** Sends a checked question back to review. Administrators only (the database checks). */
export async function reopenQuestion(_prev: ReviewState, formData: FormData): Promise<ReviewState> {
  assertStudioWritable();
  const target = reviewTarget(formData);
  if (!target) return { error: "This form is out of date. Reload the page." };

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { error: "You must be signed in." };

  const { error } = await supabase.rpc("reopen_question", { p_question_id: target.questionId });
  if (error) return { error: `Not reopened: ${error.message}` };

  revalidatePath(`/projects/${target.projectId}`);
  redirect(`/projects/${target.projectId}/review?q=${target.orderIndex + 1}`);
}
