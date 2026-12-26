"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { assertStudioWritable } from "@/lib/deployment-mode";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { configuredContentSource } from "@/lib/content-source/config";
import { ContentSourceError, describeSourceError } from "@/lib/content-source/errors";
import { isCommitSha, type ContentSourceProvider } from "@/lib/content-source/provider";
import { attachMissingFigures, importSourcePaper, resolveSourceChange } from "@/lib/content-pipeline/import-service";

/*
 * Imports from the private content repository (docs/content-pipeline.md).
 * Every action runs with the administrator's own sign-in, so row-level
 * security and the database functions check the role again. The repository
 * credential is read from server environment variables inside
 * configuredContentSource() and never leaves the server.
 */

function field(formData: FormData, name: string): string {
  const v = formData.get(name);
  return typeof v === "string" ? v.trim() : "";
}

function paperPage(commit: string, key: string, message: string, ok: boolean): never {
  redirect(`/admin/content-source/paper?commit=${encodeURIComponent(commit)}&key=${encodeURIComponent(key)}&${ok ? "ok" : "error"}=${encodeURIComponent(message)}`);
}

function projectPage(projectId: string, message: string, ok: boolean): never {
  redirect(`/projects/${encodeURIComponent(projectId)}?${ok ? "ok" : "error"}=${encodeURIComponent(message)}#source`);
}

async function adminClient() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");
  return supabase;
}

/** The configured source, refusing a paper that came from another repository. */
async function sourceFor(supabase: Awaited<ReturnType<typeof createClient>>, projectId: string) {
  const { data: imp } = await supabase.from("source_paper_imports").select("source_repository").eq("project_id", projectId).single();
  if (!imp) throw new ContentSourceError("not_found", "This paper was not imported from the content repository.");
  const source = configuredContentSource();
  if (source.repository !== imp.source_repository) {
    throw new ContentSourceError("not_configured", "This paper was imported from a different repository than the one configured.");
  }
  return source;
}

/** Rejecting a change reads nothing from the repository. */
const NO_SOURCE: ContentSourceProvider = {
  description: "none",
  resolveCommit: async () => { throw new ContentSourceError("not_configured", "No content source is needed to reject a change."); },
  readFile: async () => { throw new ContentSourceError("not_configured", "No content source is needed to reject a change."); },
};

export async function importPaper(formData: FormData) {
  assertStudioWritable();
  const supabase = await adminClient();
  const commit = field(formData, "commit");
  const key = field(formData, "key");
  if (!isCommitSha(commit)) redirect(`/admin/content-source?error=${encodeURIComponent("Pick a commit first; imports always use a full commit SHA.")}`);

  let outcome;
  try {
    const source = configuredContentSource();
    outcome = await importSourcePaper(supabase, source.provider, source.repository, commit, key);
  } catch (error) {
    paperPage(commit, key, describeSourceError(error), false);
  }

  revalidatePath("/projects");
  if (outcome.result === "created" && outcome.projectId) {
    const figures = outcome.figureFailures.length
      ? ` ${outcome.figureFailures.length} figure(s) could not be attached; use "Attach missing figures" below.`
      : "";
    projectPage(outcome.projectId, `Imported as a draft: every question is unverified and waits for review.${figures}`, outcome.figureFailures.length === 0);
  }
  if (outcome.result === "changes_pending" && outcome.projectId) {
    projectPage(outcome.projectId, `${outcome.changeCount ?? 0} source change(s) recorded. Nothing was changed until you accept them.`, true);
  }
  if (outcome.result === "identical" && outcome.projectId) {
    projectPage(outcome.projectId, "This commit has the same content as the imported one. The source baseline now points at it.", true);
  }
  if (outcome.result === "already_imported" && outcome.projectId) {
    projectPage(outcome.projectId, "This commit was already imported for this paper. Nothing changed.", true);
  }
  paperPage(commit, key, outcome.error ?? (outcome.report.errors.length ? "Fix the errors in the content repository first." : `Import result: ${outcome.result}.`), false);
}

export async function resolveChange(formData: FormData) {
  assertStudioWritable();
  const supabase = await adminClient();
  const projectId = field(formData, "project_id");
  const changeId = field(formData, "change_id");
  const decision = field(formData, "decision");
  if (decision !== "accept" && decision !== "reject") projectPage(projectId, "Choose Accept or Reject.", false);
  const accept = decision === "accept";
  const note = field(formData, "note") || null;

  let result;
  try {
    const provider = accept ? (await sourceFor(supabase, projectId)).provider : NO_SOURCE;
    result = await resolveSourceChange(supabase, provider, changeId, accept, note);
  } catch (error) {
    projectPage(projectId, describeSourceError(error), false);
  }
  revalidatePath(`/projects/${projectId}`);
  if (result.figureFailure) projectPage(projectId, `Change accepted, but its figure could not be attached (${result.figureFailure}).`, false);
  projectPage(projectId, accept ? "Change accepted. The question is unverified again and needs review." : "Change rejected. The studio copy is kept.", true);
}

export async function attachFigures(formData: FormData) {
  assertStudioWritable();
  const supabase = await adminClient();
  const projectId = field(formData, "project_id");
  let result;
  try {
    const source = await sourceFor(supabase, projectId);
    result = await attachMissingFigures(supabase, source.provider, projectId);
  } catch (error) {
    projectPage(projectId, describeSourceError(error), false);
  }
  revalidatePath(`/projects/${projectId}`);
  projectPage(
    projectId,
    result.failures.length ? `Attached ${result.attached}; ${result.failures.length} failed: ${result.failures.join("; ")}` : `Attached ${result.attached} figure(s).`,
    result.failures.length === 0,
  );
}
