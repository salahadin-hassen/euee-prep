/**
 * Server-side import of one paper from a pinned commit (docs/content-pipeline.md).
 * Next.js-free so tests can drive it with a stand-in Supabase client.
 *
 *  1. Load the snapshot at the commit; every file is checked against the manifest.
 *  2. Run the quality gates. Any error stops here and nothing is written.
 *  3. import_source_paper(): one database transaction. A first import makes a
 *     draft project of unverified questions; a later commit records changes
 *     for review; the same commit again changes nothing.
 *  4. Upload each figure to question-images and attach it. A figure that fails
 *     to upload leaves its question without a figure and is reported; running
 *     attachMissingFigures later finishes the job (paths are deterministic).
 *
 * The caller (a server action) has already checked that the user is an admin;
 * the database functions check again. Nothing here publishes anything.
 */
import type { SupabaseClient } from "@supabase/supabase-js";
import { ContentSourceError } from "../content-source/errors.ts";
import { assertCommitSha, type ContentSourceProvider } from "../content-source/provider.ts";
import { loadSnapshot } from "../content-source/snapshot.ts";
import { loadSourcePaper, type SourcePaper } from "../content-source/paper.ts";
import { checkSourcePaper, type QualityReport } from "./quality.ts";
import { buildImportPayload } from "./import-payload.ts";

export const QUESTION_IMAGES_BUCKET = "question-images";

type Client = Pick<SupabaseClient, "rpc" | "storage" | "from">;

export interface ImportOutcome {
  result: "blocked" | "would_create" | "created" | "already_imported" | "identical" | "changes" | "changes_pending" | "blocked_pending";
  projectId: string | null;
  report: QualityReport;
  changeCount?: number;
  changes?: unknown[];
  figuresAttached: number;
  figureFailures: string[];
  error?: string;
}

/** Deterministic object path: the same figure is never stored twice. */
export function figureObjectPath(projectId: string, questionId: string, sha256: string): string {
  return `${projectId}/${questionId}/${sha256}.png`;
}

function isAlreadyExists(message: string | undefined): boolean {
  return /already exists|duplicate/i.test(message ?? "");
}

async function uploadAndAttach(client: Client, projectId: string, questionId: string, figure: { sha256: string; bytes: Uint8Array }): Promise<string | null> {
  const path = figureObjectPath(projectId, questionId, figure.sha256);
  const { error: uploadError } = await client.storage
    .from(QUESTION_IMAGES_BUCKET)
    .upload(path, figure.bytes, { contentType: "image/png", upsert: false });
  if (uploadError && !isAlreadyExists(uploadError.message)) return `upload failed (${uploadError.message})`;
  const { error } = await client.rpc("set_question_image_path", { p_question_id: questionId, p_project_id: projectId, p_image_path: path });
  return error ? `could not attach (${error.message})` : null;
}

export async function loadPinnedPaper(provider: ContentSourceProvider, repository: string, commitSha: string, paperKey: string): Promise<SourcePaper> {
  assertCommitSha(commitSha);
  const snapshot = await loadSnapshot(provider, repository, commitSha);
  return loadSourcePaper(snapshot, paperKey);
}

export async function importSourcePaper(
  client: Client,
  provider: ContentSourceProvider,
  repository: string,
  commitSha: string,
  paperKey: string,
  options: { dryRun?: boolean } = {},
): Promise<ImportOutcome> {
  const paper = await loadPinnedPaper(provider, repository, commitSha, paperKey);
  const report = checkSourcePaper(paper);
  const base = { report, figuresAttached: 0, figureFailures: [] as string[] };
  if (report.errors.length > 0) return { ...base, result: "blocked", projectId: null };

  const { data, error } = await client.rpc("import_source_paper", { p_payload: buildImportPayload(paper), p_dry_run: options.dryRun === true });
  if (error) return { ...base, result: "blocked", projectId: null, error: error.message };
  const out = data as { result: ImportOutcome["result"]; project_id?: string; change_count?: number; changes?: unknown[]; questions?: { source_key: string; question_id: string; figure_sha256: string | null }[] };

  const outcome: ImportOutcome = { ...base, result: out.result, projectId: out.project_id ?? null, changeCount: out.change_count, changes: out.changes };
  if (out.result === "created" && out.project_id && out.questions) {
    const bySource = new Map(paper.questions.map((q) => [q.sourceKey, q]));
    for (const row of out.questions) {
      const figure = bySource.get(row.source_key)?.figure;
      if (!row.figure_sha256 || !figure) continue;
      const failure = await uploadAndAttach(client, out.project_id, row.question_id, figure);
      if (failure) outcome.figureFailures.push(`${row.source_key}: ${failure}`);
      else outcome.figuresAttached++;
    }
  }
  return outcome;
}

/**
 * Attaches source figures to questions that should have one but do not (a
 * figure upload that failed during import). Reads the figures at the paper's
 * baseline commit and only uses a figure whose hash is the one recorded.
 */
export async function attachMissingFigures(
  client: Client,
  provider: ContentSourceProvider,
  projectId: string,
): Promise<{ attached: number; failures: string[] }> {
  const { data: imp, error } = await client.from("source_paper_imports")
    .select("source_repository, paper_key, baseline_commit_sha").eq("project_id", projectId).single();
  if (error || !imp) throw new ContentSourceError("not_found", "This paper was not imported from the content repository.");
  const { data: rows, error: qError } = await client.from("questions")
    .select("id, source_key, source_hashes, image_path, source_figure_declined").eq("project_id", projectId);
  if (qError) throw new ContentSourceError("unavailable", "Could not read the paper's questions.");
  const missing = ((rows ?? []) as { id: string; source_key: string | null; source_hashes: { figure?: string | null } | null; image_path: string | null; source_figure_declined?: boolean }[])
    // A picture an editor removed on purpose is not put back.
    .filter((q) => q.source_key && q.source_hashes?.figure && !q.image_path && !q.source_figure_declined);
  if (missing.length === 0) return { attached: 0, failures: [] };
  const paper = await loadPinnedPaper(provider, imp.source_repository, imp.baseline_commit_sha, imp.paper_key);
  const bySource = new Map(paper.questions.map((q) => [q.sourceKey, q]));
  let attached = 0;
  const failures: string[] = [];
  for (const q of missing) {
    const figure = bySource.get(q.source_key!)?.figure;
    if (!figure || figure.sha256 !== q.source_hashes!.figure) {
      failures.push(`${q.source_key}: the figure at the baseline commit does not match the recorded hash`);
      continue;
    }
    const failure = await uploadAndAttach(client, projectId, q.id, figure);
    if (failure) failures.push(`${q.source_key}: ${failure}`);
    else attached++;
  }
  return { attached, failures };
}

/**
 * Accepts or rejects one pending source change. For a figure change, the new
 * figure is read at the change's commit, checked against its recorded hash,
 * uploaded, and only then is the change accepted. An added question's figure
 * is attached right after the question is created.
 */
export async function resolveSourceChange(
  client: Client,
  provider: ContentSourceProvider,
  changeId: string,
  accept: boolean,
  note: string | null,
): Promise<{ questionId: string; figureFailure: string | null }> {
  const { data: change, error } = await client.from("source_question_changes")
    .select("id, kind, source_key, question_id, after, run_id, import_id, status").eq("id", changeId).single();
  if (error || !change) throw new ContentSourceError("not_found", "Source change not found.");
  const figureSha: string | null = change.kind === "figure_changed"
    ? (change.after?.figure_sha256 ?? null)
    : change.kind === "added" ? (change.after?.question?.figure_sha256 ?? null) : null;

  let figure: { sha256: string; bytes: Uint8Array } | null = null;
  let projectId: string | null = null;
  if (accept && figureSha) {
    const { data: run } = await client.from("source_import_runs").select("commit_sha").eq("id", change.run_id).single();
    const { data: imp } = await client.from("source_paper_imports").select("project_id, source_repository, paper_key").eq("id", change.import_id).single();
    if (!run || !imp) throw new ContentSourceError("not_found", "The import this change belongs to was not found.");
    projectId = imp.project_id;
    const paper = await loadPinnedPaper(provider, imp.source_repository, run.commit_sha, imp.paper_key);
    const q = paper.questions.find((x) => x.sourceKey === change.source_key);
    if (!q?.figure || q.figure.sha256 !== figureSha) {
      throw new ContentSourceError("integrity", "The figure at that commit does not match the change's recorded hash.");
    }
    figure = q.figure;
  }

  let imagePath: string | null = null;
  if (figure && change.kind === "figure_changed" && projectId) {
    imagePath = figureObjectPath(projectId, change.question_id, figure.sha256);
    const { error: uploadError } = await client.storage.from(QUESTION_IMAGES_BUCKET)
      .upload(imagePath, figure.bytes, { contentType: "image/png", upsert: false });
    if (uploadError && !isAlreadyExists(uploadError.message)) {
      throw new ContentSourceError("unavailable", `The new figure could not be uploaded (${uploadError.message}).`);
    }
  }

  const { data: questionId, error: rpcError } = await client.rpc("resolve_source_change", {
    p_change_id: changeId, p_accept: accept, p_note: note, p_image_path: imagePath,
  });
  if (rpcError) throw new ContentSourceError("invalid_request", rpcError.message);

  let figureFailure: string | null = null;
  if (figure && change.kind === "added" && projectId) {
    figureFailure = await uploadAndAttach(client, projectId, questionId as string, figure);
  }
  return { questionId: questionId as string, figureFailure };
}
