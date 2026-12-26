"use server";

import { revalidatePath } from "next/cache";
import { requireAdmin } from "@/lib/auth/staff";
import { assertStudioWritable } from "@/lib/deployment-mode";
import { PaperFileError, type PaperFile } from "@/lib/paper-files";
import { checkPaper, publishPaper, type PaperCheck } from "@/lib/publish-pack";
import { createClient } from "@/lib/supabase/server";
import { MAX_UPLOAD_BYTES } from "@/lib/upload-limits";

const MAX_FILES = 200;

async function filesFrom(form: FormData): Promise<PaperFile[]> {
  const files = form.getAll("file").filter((f): f is File => f instanceof File);
  if (files.length > MAX_FILES || files.reduce((n, f) => n + f.size, 0) > MAX_UPLOAD_BYTES) throw new PaperFileError("These files are too large for one paper.");
  return Promise.all(files.map(async (f) => ({ name: f.name, bytes: new Uint8Array(await f.arrayBuffer()) })));
}

/** Our own messages are for the person; anything else is logged and stays here. */
function said(error: unknown): string {
  if (error instanceof PaperFileError) return error.message;
  console.error("paper action failed", error instanceof Error ? error.name : "unknown");
  return "Something went wrong and nothing was published. Try again.";
}

/** Reads the files and compares them with the paper students have. Writes nothing. */
export async function checkFiles(form: FormData): Promise<{ check: PaperCheck; error: null } | { check: null; error: string }> {
  const supabase = await createClient();
  const { error } = await requireAdmin(supabase, "check a paper");
  if (error) return { check: null, error };
  try {
    return { check: await checkPaper(supabase, await filesFrom(form)), error: null };
  } catch (e) {
    return { check: null, error: said(e) };
  }
}

export async function publishFiles(form: FormData): Promise<{ published: { packId: string; version: string }; error: null } | { published: null; error: string }> {
  assertStudioWritable();
  const supabase = await createClient();
  const { error } = await requireAdmin(supabase, "publish a paper");
  if (error) return { published: null, error };
  try {
    const live = String(form.get("live") ?? "");
    const published = await publishPaper(supabase, await filesFrom(form), { fingerprint: String(form.get("fingerprint") ?? ""), live: live || null });
    revalidatePath("/papers", "layout");
    return { published, error: null };
  } catch (e) {
    return { published: null, error: said(e) };
  }
}
