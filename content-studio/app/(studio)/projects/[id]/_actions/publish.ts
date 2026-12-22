"use server";

import { createClient } from "@/lib/supabase/server";
import {
  CONTENT_PACK_FILENAME,
  assertProjectReady,
  buildContentPack,
  createPackZip,
  packIdCollisions,
  type ExportProject,
  type ExportQuestion,
} from "@/lib/export-pack";
import { loadQuestionImages } from "@/lib/question-images";
import {
  latestPackVersion,
  nextPackVersion,
  packContentFingerprint,
  readPackZip,
  type PreviousPack,
} from "@/lib/pack-versioning";
import {
  PUBLISHED_PAPERS_BUCKET,
  buildPublishedPaperRow,
  publishedPaperStoragePath,
  type PublishedPaperRow,
} from "@/lib/published-papers";

export interface PublishResult {
  error: string | null;
  packId: string | null;
  packVersion: string | null;
  storagePath: string | null;
}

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
  const failed = (error: string): PublishResult => ({
    error,
    packId: null,
    packVersion: null,
    storagePath: null,
  });

  const projectId = formData.get("project_id") as string;
  if (!projectId) return failed("Missing project ID.");

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return failed("You must be signed in.");

  const { data: profile } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", user.id)
    .single();
  const role = profile?.role;
  if (role !== "owner" && role !== "admin") {
    return failed("Only admins can publish.");
  }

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
    };
  }
  if (decision.version !== pack.pack_version) {
    pack = buildContentPack(typed, typedQuestions, undefined, images, decision.version);
  }
  const packVersion = pack.pack_version as string;
  const storagePath = publishedPaperStoragePath(packId, packVersion);

  const zipBytes = await createPackZip(pack);

  const { error: uploadError } = await supabase.storage
    .from(PUBLISHED_PAPERS_BUCKET)
    .upload(storagePath, zipBytes, {
      contentType: "application/zip",
      // The version chosen above has no catalog row yet, so this can only
      // replace a ZIP left behind by a publish that failed half way.
      upsert: true,
    });
  if (uploadError) return failed(`Failed to store pack ZIP: ${uploadError.message}`);

  let row: PublishedPaperRow;
  try {
    row = buildPublishedPaperRow(pack, zipBytes.byteLength);
  } catch (e) {
    return failed((e as Error).message);
  }

  const { error: publishError } = await supabase
    .from("published_papers")
    .upsert(row, { onConflict: "pack_id,pack_version" });
  if (publishError) return failed(`Failed to register published paper: ${publishError.message}`);

  return { error: null, packId, packVersion, storagePath };
}
