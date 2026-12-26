"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { SUBJECTS_BY_STREAM } from "@/lib/subjects";
import { requireAdmin } from "@/lib/auth/staff";
import { MAX_EXAM_YEAR, MIN_EXAM_YEAR } from "@/lib/published-papers";

export type CreateProjectState = {
  error: string | null;
};

export async function createProject(
  _prev: CreateProjectState,
  formData: FormData,
): Promise<CreateProjectState> {
  assertStudioWritable();
  const supabase = await createClient();

  const admin = await requireAdmin(supabase, "create papers");
  if (admin.error) return { error: admin.error };

  const title = formData.get("title");
  const examYear = formData.get("exam_year");
  const subject = formData.get("subject");
  const stream = formData.get("stream");

  if (
    typeof title !== "string" ||
    title.trim().length === 0 ||
    typeof examYear !== "string" ||
    examYear.trim().length === 0 ||
    typeof subject !== "string" ||
    subject.trim().length === 0 ||
    typeof stream !== "string" ||
    stream.trim().length === 0
  ) {
    return { error: "All fields are required." };
  }

  // Ethiopian calendar years. parseInt would take "2016 E.C." or "20x6" silently.
  const parsedYear = /^\d{4}$/.test(examYear.trim()) ? Number(examYear) : 0;
  if (parsedYear < MIN_EXAM_YEAR || parsedYear > MAX_EXAM_YEAR) {
    return { error: `Exam year must be an Ethiopian year between ${MIN_EXAM_YEAR} and ${MAX_EXAM_YEAR}.` };
  }

  if (stream !== "natural_science" && stream !== "social_science") {
    return { error: "Stream must be natural science or social science." };
  }

  if (!SUBJECTS_BY_STREAM[stream].includes(subject.trim())) {
    return { error: "That subject is not part of the selected stream." };
  }

  const { data: projectId, error } = await supabase.rpc("create_project", {
    p_title: title.trim(),
    p_exam_year: parsedYear,
    p_subject: subject.trim(),
    p_stream: stream,
  });

  if (error || !projectId) {
    return { error: `Failed to create project: ${error?.message ?? "No project was created."}` };
  }

  redirect(`/projects/${projectId}`);
}
