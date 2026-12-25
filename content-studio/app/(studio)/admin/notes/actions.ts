"use server";

import { redirect } from "next/navigation";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { assertStudioWritable } from "@/lib/deployment-mode";
import { publishNotes } from "@/lib/notes";
import { createClient } from "@/lib/supabase/server";

function back(message: string, ok: boolean): never {
  redirect(`/admin/notes?${ok ? "ok" : "error"}=${encodeURIComponent(message)}`);
}

export async function uploadNotes(formData: FormData) {
  assertStudioWritable();
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  if (formData.get("checked") !== "yes") back("A subject teacher must check the notes before students see them.", false);
  const file = formData.get("file");
  if (!(file instanceof File) || file.size === 0) back("Choose the notes file first.", false);

  const result = await publishNotes(supabase, new Uint8Array(await file.arrayBuffer()));
  if ("error" in result) back(result.error, false);
  const { subject_slug, version, unit_count } = result.published;
  back(`Published ${subject_slug} ${version} with ${unit_count} units.`, true);
}
