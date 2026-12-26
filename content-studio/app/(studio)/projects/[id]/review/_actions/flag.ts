"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";
import { afterHref, reviewTarget } from "@/lib/review-queue";

export type FlagState = { error: string | null };

export async function flagQuestion(_prev: FlagState, formData: FormData): Promise<FlagState> {
  assertStudioWritable();
  const target = reviewTarget(formData);
  if (!target) return { error: "This form is out of date. Reload the page." };

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { error: "You must be signed in." };

  const { error } = await supabase.rpc("flag_question", {
    p_question_id: target.questionId,
    p_flag_note: String(formData.get("flag_note") ?? "").trim(),
  });
  if (error) return { error: `Not flagged: ${error.message}` };

  revalidatePath(`/projects/${target.projectId}`);
  redirect(afterHref(target.projectId, target.orderIndex, target.assignmentId));
}
