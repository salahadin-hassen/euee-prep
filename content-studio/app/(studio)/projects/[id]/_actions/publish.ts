"use server";

import { assertStudioWritable } from "@/lib/deployment-mode";
import { createClient } from "@/lib/supabase/server";
import { requireAdmin } from "@/lib/auth/staff";
import { publishApprovedProject, type PublishResult } from "@/lib/publish-pack";

export type { PublishResult };

/**
 * Publish an approved paper: build the signed v3 pack, upload its ZIP to the
 * private `published-papers` bucket, and register one `published_papers`
 * catalog row. The student app downloads from this catalog — it never imports
 * files by hand.
 *
 * Versions (docs/content-versioning.md): the first publish is 1.0.0. A later
 * publish with changed content gets the next patch version beside the old
 * one, so installed copies see an update. Unchanged content is not published
 * again; the newest version stays as it is.
 */
export async function publishContentPack(formData: FormData): Promise<PublishResult> {
  assertStudioWritable();
  const failed = (error: string): PublishResult => ({
    error,
    packId: null,
    packVersion: null,
    storagePath: null,
  });

  const projectId = formData.get("project_id") as string;
  if (!projectId) return failed("Missing project ID.");

  const supabase = await createClient();
  const admin = await requireAdmin(supabase, "publish");
  if (admin.error) return failed(admin.error);

  return publishApprovedProject(supabase, projectId);
}
