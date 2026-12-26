/**
 * Checking and publishing a paper, kept free of Next.js so tests can drive it
 * with a stand-in Supabase client. The caller must already have checked that
 * the user is an owner or admin; the database policies check it again.
 *
 * Versions (docs/content-versioning.md): the first publish is 1.0.0. A
 * correction gets the next patch version beside the old one, so installed
 * copies see an update. A stored version is never replaced.
 */
import type { SupabaseClient } from "@supabase/supabase-js";
import { CONTENT_PACK_FILENAME, createPackZip } from "./export-pack.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { latestPackVersion, nextPackVersion, packContentFingerprint, readPackZip } from "./pack-versioning.ts";
import { comparePapers, packQuestions, type PackQuestion, type PaperChanges } from "./paper-changes.ts";
import { buildPaperPack, PaperFileError, readPaperFiles, type PaperFile, type PaperIdentity, type PaperIssue } from "./paper-files.ts";
import { PUBLISHED_PAPERS_BUCKET, buildPublishedPaperRow, publishedPaperStoragePath, type PublishedPaperRow } from "./published-papers.ts";

export interface LivePaper { row: PublishedPaperRow; versions: PublishedPaperRow[]; pack: Record<string, unknown> }

/** The paper students have now, or null when they do not have it. Throws when that cannot be told. */
export async function readLivePaper(supabase: SupabaseClient, packId: string): Promise<LivePaper | null> {
  const { data, error } = await supabase.from("published_papers").select("*").eq("pack_id", packId);
  if (error) throw new PaperFileError("Could not read the published papers. Try again.");
  const versions = (data ?? []) as PublishedPaperRow[];
  const latest = latestPackVersion(versions.map((r) => r.pack_version));
  if (!latest) return null;
  const row = versions.find((r) => r.pack_version === latest)!;
  const { data: blob } = await supabase.storage.from(PUBLISHED_PAPERS_BUCKET).download(row.storage_path);
  try {
    const pack = await readPackZip(await blob!.arrayBuffer(), CONTENT_PACK_FILENAME);
    if (pack.pack_id !== packId || !Array.isArray(pack.questions)) throw new Error("not this paper");
    return { row, versions, pack };
  } catch {
    // Without it nobody can say what would change, so nothing goes over it.
    throw new PaperFileError(`Version ${latest}, the one students have, could not be opened. Try again.`);
  }
}

export interface PaperCheck {
  identity: PaperIdentity;
  problems: PaperIssue[];
  hints: PaperIssue[];
  /** The version students have, or null for a new paper. */
  live: string | null;
  /** The version publishing would make; null when there is nothing to publish. */
  next: string | null;
  changes: PaperChanges | null;
  /** The whole paper as students would get it (new papers only, to read through). */
  questions: PackQuestion[];
  count: number;
  /** Names exactly what was checked; publishing refuses anything else. */
  fingerprint: string | null;
}

async function prepare(supabase: SupabaseClient, files: readonly PaperFile[]) {
  const build = readPaperFiles(files);
  const live = await readLivePaper(supabase, build.identity.packId);
  const title = live ? live.row.title : null;
  const pack = build.problems.length === 0 ? buildPaperPack(build, title) : null;
  const changes = live && pack ? comparePapers(packQuestions(live.pack), packQuestions(pack)) : null;
  const fingerprint = pack ? packContentFingerprint(pack) : null;
  const decision = fingerprint ? nextPackVersion(live && { version: live.row.pack_version, fingerprint: packContentFingerprint(live.pack) }, fingerprint) : null;
  const check: PaperCheck = {
    identity: build.identity,
    problems: changes?.refusal ? [{ question: null, booklet: null, text: changes.refusal }] : build.problems,
    hints: build.hints,
    live: live?.row.pack_version ?? null,
    next: decision && !decision.unchanged && !changes?.refusal ? decision.version : null,
    changes,
    questions: pack && !live ? packQuestions(pack) : [],
    count: build.questions.length,
    fingerprint,
  };
  return { build, title, check };
}

/** Reads and compares; writes nothing. */
export async function checkPaper(supabase: SupabaseClient, files: readonly PaperFile[]): Promise<PaperCheck> {
  return (await prepare(supabase, files)).check;
}

/** Publishes exactly the paper that was checked, on top of exactly the version it was compared with. */
export async function publishPaper(
  supabase: SupabaseClient,
  files: readonly PaperFile[],
  agreed: { fingerprint: string; live: string | null },
  env: Record<string, string | undefined> = process.env,
): Promise<{ packId: string; version: string }> {
  // Before any read, so a preview never even downloads the old ZIP.
  const blocked = writeBlockedMessage(env);
  if (blocked) throw new PaperFileError(blocked);

  const { build, title, check } = await prepare(supabase, files);
  if (check.problems.length > 0) throw new PaperFileError("The paper has problems to fix first. Check it again.");
  const { packId } = build.identity;
  const moved = () => new PaperFileError("This paper was published again since you checked it. Check your files once more to see what would change now.");
  if (check.live !== agreed.live) throw moved();
  if (check.fingerprint !== agreed.fingerprint) throw new PaperFileError("The files are not the ones you checked. Check them again.");
  if (!check.next) throw new PaperFileError("Nothing to publish: students already have exactly this paper.");

  let version = check.next;
  for (let attempt = 0; attempt < 5; attempt++) {
    const pack = buildPaperPack(build, title, version);
    const bytes = await createPackZip(pack);
    const { error: uploadError } = await supabase.storage
      .from(PUBLISHED_PAPERS_BUCKET)
      .upload(publishedPaperStoragePath(packId, version), bytes, { contentType: "application/zip", upsert: false });
    if (uploadError) {
      if (!/already exists|duplicate/i.test(uploadError.message)) throw new PaperFileError("The paper could not be stored. Nothing changed for students. Try again.");
      // Either someone published meanwhile, or an earlier try stored its file
      // and failed before listing it. Only the second may go on, one version up.
      const now = await readLivePaper(supabase, packId);
      if ((now?.row.pack_version ?? null) !== agreed.live) throw moved();
      version = nextPackVersion({ version, fingerprint: null }, "").version;
      continue;
    }
    const { error } = await supabase.from("published_papers").insert(buildPublishedPaperRow(pack, bytes.byteLength));
    if (error) throw new PaperFileError("The paper was stored but could not be listed, so students do not see it. Try again.");
    return { packId, version };
  }
  throw new PaperFileError("The paper could not be published. Nothing changed for students. Try again later.");
}
