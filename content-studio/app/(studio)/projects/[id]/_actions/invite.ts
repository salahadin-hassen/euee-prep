"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { createClient } from "@/lib/supabase/server";
import { UUID } from "@/lib/review-queue";

export type InviteState = {
  error: string | null;
  success: boolean;
};

export async function inviteHelper(
  _prev: InviteState,
  formData: FormData,
): Promise<InviteState> {
  assertStudioWritable();
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { error: "You must be signed in.", success: false };

  const projectId = formData.get("project_id") as string;
  const reviewerId = String(formData.get("reviewer_id") ?? "");
  if (!projectId || !UUID.test(reviewerId)) return { error: "Choose a reviewer.", success: false };

  const startValue = String(formData.get("start_question") ?? "").trim();
  const endValue = String(formData.get("end_question") ?? "").trim();
  const startQuestion = startValue ? Number(startValue) : null;
  const endQuestion = endValue ? Number(endValue) : null;
  if ((startQuestion === null) !== (endQuestion === null)
      || (startQuestion !== null && endQuestion !== null && (!Number.isInteger(startQuestion) || !Number.isInteger(endQuestion) || startQuestion < 1 || endQuestion < startQuestion))) {
    return { error: "Enter a valid question range, or leave both range fields empty.", success: false };
  }

  const { error: insertError } = await supabase.rpc("assign_reviewer", {
    p_project_id: projectId,
    p_reviewer_id: reviewerId,
    p_start_order_index: startQuestion === null ? null : startQuestion - 1,
    p_end_order_index: endQuestion === null ? null : endQuestion - 1,
  });

  if (insertError) {
    return { error: `Couldn't add them: ${insertError.message}`, success: false };
  }

  return { error: null, success: true };
}
