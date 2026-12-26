/**
 * The publish steps behind the studio's Publish button, kept free of Next.js
 * so tests can drive them with a stand-in Supabase client. The caller must
 * already have checked that the user is an owner or admin; the database
 * policies check it again.
 *
 * Versions (docs/content-versioning.md): the first publish is 1.0.0. A later
 * publish with changed content gets the next patch version beside the old
 * one, so installed copies see an update. Unchanged content is not published
 * again; the newest version stays as it is.
 */
import type { SupabaseClient } from "@supabase/supabase-js";
import {
  CONTENT_PACK_FILENAME,
  assertProjectReady,
  buildContentPack,
  createPackZip,
  packIdCollisions,
  type ExportProject,
  type ExportQuestion,
} from "./export-pack.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { loadQuestionImages } from "./question-images.ts";
import {
  latestPackVersion,
  nextPackVersion,
  packContentFingerprint,
  readPackZip,
  type PreviousPack,
} from "./pack-versioning.ts";
import {
  PUBLISHED_PAPERS_BUCKET,
  buildPublishedPaperRow,
  publishedPaperStoragePath,
  type PublishedPaperRow,
} from "./published-papers.ts";

export interface PublishResult {
  error: string | null;
  packId: string | null;
  packVersion: string | null;
  storagePath: string | null;
  /** True when the content matched the newest version and nothing was written. */
  unchanged?: boolean;
}

/**
 * The rights and review gate for papers imported from the content repository
 * (migration 20261224000000, docs/content-pipeline.md). Returns a reason to
 * refuse, or null to go ahead. A paper that was not imported from the
 * repository is not gated, so manual uploads publish as before; so does
 * every paper while the migration is not applied (none can have been
 * imported then). Any other failure refuses: the gate fails closed.
 */
export async function distributionGate(supabase: SupabaseClient, projectId: string): Promise<string | null> {
  const { data, error } = await supabase.rpc("paper_distribution_eligibility", { p_project_id: projectId });
  if (error) {
    const missing = error.code === "PGRST202" || error.code === "42883";
    return missing ? null : `Could not check whether this paper may be distributed: ${error.message}`;
  }
  const result = data as { eligible?: unknown; reason?: unknown } | null;
  if (result && result.eligible === true) return null;
  return `Publishing is blocked: ${typeof result?.reason === "string" ? result.reason : "the paper is not eligible for distribution."}`;
}

export async function publishApprovedProject(
  supabase: SupabaseClient,
  projectId: string,
  env: Record<string, string | undefined> = process.env,
): Promise<PublishResult> {
  const failed = (error: string): PublishResult => ({
    error,
    packId: null,
    packVersion: null,
    storagePath: null,
  });

  // Checked before any read, so a preview never even downloads the old ZIP.
  const blocked = writeBlockedMessage(env);
  if (blocked) return failed(blocked);

  const { data: project, error: projectError } = await supabase
    .from("projects")
    // "*" so exam_round is picked up once its migration is applied.
    .select("*")
    .eq("id", projectId)
    .single();

  if (projectError || !project) return failed("Paper not found.");
  const typed = project as ExportProject;

  try {
    assertProjectReady(typed);
  } catch (e) {
    return failed((e as Error).message);
  }

  const gate = await distributionGate(supabase, projectId);
  if (gate) return failed(gate);

  const { data: sameYear, error: sameYearError } = await supabase
    .from("projects")
    .select("*")
    .eq("exam_year", typed.exam_year);
  if (sameYearError) return failed(`Failed to check for duplicate papers: ${sameYearError.message}`);
  const clashes = packIdCollisions(typed, (sameYear ?? []) as ExportProject[]);
  if (clashes.length > 0) {
    return failed(
      `Another paper ("${clashes[0].title}") has the same subject, year and stream. ` +
        "Publishing this one would replace it on students' phones. " +
        "Mark one of them as a re-sit (exam round 2) or merge them first.",
    );
  }

  const { data: questions, error: questionsError } = await supabase
    .from("questions")
    .select("id, order_index, question_text, choices, correct_answer, explanation, explanation_draft, source_pdf_page, image_path, status, verified_by, verified_at")
    .eq("project_id", projectId)
    .order("order_index", { ascending: true });

  if (questionsError) return failed(`Failed to fetch questions: ${questionsError.message}`);

  const typedQuestions = (questions ?? []) as unknown as ExportQuestion[];

  let pack: Record<string, unknown>;
  let images: ReadonlyMap<string, string>;
  try {
    images = await loadQuestionImages(supabase, typedQuestions);
    pack = buildContentPack(typed, typedQuestions, undefined, images);
  } catch (e) {
    return failed((e as Error).message);
  }

  const packId = pack.pack_id as string;

  const { data: existing, error: existingError } = await supabase
    .from("published_papers")
    .select("pack_version, storage_path")
    .eq("pack_id", packId);
  if (existingError) return failed(`Failed to read published versions: ${existingError.message}`);

  let previous: PreviousPack | null = null;
  const rows = (existing ?? []) as { pack_version: string; storage_path: string }[];
  const latest = latestPackVersion(rows.map((r) => r.pack_version));
  if (latest) {
    const latestRow = rows.find((r) => r.pack_version === latest)!;
    let fingerprint: string | null = null;
    const { data: blob } = await supabase.storage
      .from(PUBLISHED_PAPERS_BUCKET)
      .download(latestRow.storage_path);
    if (blob) {
      try {
        const published = await readPackZip(await blob.arrayBuffer(), CONTENT_PACK_FILENAME);
        fingerprint = packContentFingerprint(published);
      } catch {
        fingerprint = null;
      }
    }
    previous = { version: latest, fingerprint };
  }

  const decision = nextPackVersion(previous, packContentFingerprint(pack));
  if (decision.unchanged) {
    return {
      error: null,
      packId,
      packVersion: decision.version,
      storagePath: publishedPaperStoragePath(packId, decision.version),
      unchanged: true,
    };
  }
  // A stored version is never replaced: students may already have it. When the
  // file exists (another publish at the same moment, or one that failed half
  // way), this publish takes the next version instead.
  let packVersion = decision.version;
  let storagePath = "";
  let zipBytes: Uint8Array | null = null;
  for (let attempt = 0; attempt < 5 && !zipBytes; attempt++) {
    if (packVersion !== pack.pack_version) {
      pack = buildContentPack(typed, typedQuestions, undefined, images, packVersion);
    }
    storagePath = publishedPaperStoragePath(packId, packVersion);
    const bytes = await createPackZip(pack);
    const { error: uploadError } = await supabase.storage
      .from(PUBLISHED_PAPERS_BUCKET)
      .upload(storagePath, bytes, { contentType: "application/zip", upsert: false });
    if (!uploadError) zipBytes = bytes;
    else if (/already exists|duplicate/i.test(uploadError.message)) {
      packVersion = nextPackVersion({ version: packVersion, fingerprint: null }, "").version;
    } else return failed(`Failed to store pack ZIP: ${uploadError.message}`);
  }
  if (!zipBytes) return failed("Someone else is publishing this paper. Try again in a minute.");

  let row: PublishedPaperRow;
  try {
    row = buildPublishedPaperRow(pack, zipBytes.byteLength);
  } catch (e) {
    return failed((e as Error).message);
  }

  const { error: publishError } = await supabase
    .from("published_papers")
    .insert(row);
  if (publishError) return failed(`Failed to register published paper: ${publishError.message}`);

  return { error: null, packId, packVersion, storagePath };
}
