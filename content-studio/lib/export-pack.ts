/**
 * Pure content-pack export transformation for Content Studio.
 *
 * Everything in this module is side-effect free so tests can execute the real
 * export path. `_actions/export.ts` only wraps this module with authentication,
 * database access, and download transport.
 *
 * The pack produced here is the shared v3 content-pack contract implemented by:
 * - the Flutter importer (`lib/features/content/domain/services/content_pack_validator.dart`)
 * - the pipeline validator (`tools/content_pipeline/validate_pack.py`)
 * The checksum comes from `lib/checksum.ts`, which is byte-compatible with the
 * Dart `ContentChecksum` and the Python `pack_checksum.compute_checksum`.
 */

import JSZip from "jszip";
import { computeChecksum } from "./checksum.ts";
import { FIRST_PACK_VERSION, parsePackVersion } from "./pack-versioning.ts";

/** Name of the single file the export ZIP contains. */
export const CONTENT_PACK_FILENAME = "content-pack.json";

/** Exact values allowed by the `projects.stream` CHECK constraint. */
export const CONTENT_PACK_STREAMS = ["natural_science", "social_science"] as const;

export type ContentPackStream = (typeof CONTENT_PACK_STREAMS)[number];

/**
 * Maps a stored `projects.stream` value onto its v3 pack value.
 *
 * Keys are the exact values the database can hold — deliberately explicit and
 * deterministic: no case folding, no trimming, no display-name aliases. Any
 * other value throws instead of silently exporting a malformed pack.
 */
const STREAM_MAP: Record<string, ContentPackStream> = {
  natural_science: "natural_science",
  social_science: "social_science",
};

export function normalizeStream(stream: string): ContentPackStream {
  const normalized = STREAM_MAP[stream];
  if (!normalized) {
    throw new Error(
      `Unknown stream: "${stream}". Expected "natural_science" or "social_science".`,
    );
  }
  return normalized;
}

export interface ExportProject {
  id: string;
  title: string;
  exam_year: number;
  subject: string;
  stream: string;
  status: string;
  /**
   * Which sitting of that year's exam this is. Null or 1 for the main sitting;
   * 2 and up for a re-sit. Optional until the `exam_round` migration is
   * applied (docs/content-versioning.md).
   */
  exam_round?: number | null;
}

export interface ExportQuestion {
  id: string;
  order_index: number;
  question_text: string;
  choices: string[];
  correct_answer: string;
  explanation: string;
  explanation_draft: string | null;
  source_pdf_page: number | null;
  status: string;
  verified_by: string | null;
  verified_at: string | null;
  image_path?: string | null;
}

export function slugify(value: string): string {
  return value
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
}

/**
 * The pack id a paper keeps for life: `<subject>-<year>-<stream>`, plus
 * `-r<n>` for a re-sit. The main sitting has no suffix so ids already on
 * students' phones keep matching.
 */
export function packIdFor(project: Pick<ExportProject, "subject" | "exam_year" | "stream" | "exam_round">): string {
  const base = `${slugify(project.subject)}-${project.exam_year}-${normalizeStream(project.stream)}`;
  const round = project.exam_round ?? 1;
  if (!Number.isInteger(round) || round < 1) {
    throw new Error(`Invalid exam round: ${round}.`);
  }
  return round === 1 ? base : `${base}-r${round}`;
}

/**
 * Other papers that would publish under the same pack id. Publishing one of
 * them would replace the other on students' phones, so publish refuses.
 */
export function packIdCollisions<T extends ExportProject>(project: ExportProject, others: readonly T[]): T[] {
  const id = packIdFor(project);
  return others.filter((other) => {
    if (other.id === project.id) return false;
    try {
      return packIdFor(other) === id;
    } catch {
      return false;
    }
  });
}

/**
 * Rejects a project that cannot be exported yet and returns its normalized
 * stream. Throws with the same messages the server action surfaces to the UI.
 */
export function assertProjectReady(project: ExportProject): ContentPackStream {
  if (project.status !== "approved") {
    throw new Error("Paper must be approved before export.");
  }
  return normalizeStream(project.stream);
}

/**
 * What the app's importer refuses (content_pack_validator.dart), and an
 * explanation nobody checked. One such question makes the whole paper fail to
 * install, so it is stopped here. Returns the rest of "Question N …", or null.
 */
export function questionProblem(q: Pick<ExportQuestion, "question_text" | "choices" | "explanation" | "explanation_draft">): string | null {
  if (!q.question_text?.trim()) return "has no question text.";
  if (!Array.isArray(q.choices) || q.choices.length < 2) return "needs at least two choices.";
  const choices = q.choices.map((c) => (typeof c === "string" ? c.trim() : ""));
  if (choices.some((c) => c === "")) return "has an empty choice.";
  if (new Set(choices).size !== choices.length) return "has two choices that are the same.";
  if (!q.explanation?.trim() && q.explanation_draft?.trim()) {
    return "has an explanation nobody has reviewed. Reopen the question, read it, and save.";
  }
  return null;
}

/**
 * Validate the rows and build the signed v3 pack for one approved project.
 *
 * Throws (never returns partial data) when a question is unverified, lacks
 * verification metadata, has no correct answer, or would produce a duplicate
 * or out-of-range `correct_choice_index`.
 *
 * `images` maps question id to its data URI; a question with an `image_path`
 * but no entry throws, so a paper never ships with a missing figure.
 *
 * `generatedAt` is injectable so tests can build a deterministic pack.
 */
export function buildContentPack(
  project: ExportProject,
  questions: ExportQuestion[],
  generatedAt: string = new Date().toISOString(),
  images: ReadonlyMap<string, string> = new Map(),
  packVersion: string = FIRST_PACK_VERSION,
): Record<string, unknown> {
  parsePackVersion(packVersion);
  const stream = assertProjectReady(project);

  if (!questions || questions.length === 0) {
    throw new Error("No questions found.");
  }

  for (const q of questions) {
    if (q.status !== "verified") {
      throw new Error(`Question ${q.order_index + 1} is not verified (status: ${q.status}).`);
    }
    if (!q.verified_by || !q.verified_at) {
      throw new Error(`Question ${q.order_index + 1} is missing verification metadata.`);
    }
    if (!q.correct_answer) {
      throw new Error(`Question ${q.order_index + 1} has no correct answer.`);
    }
    const problem = questionProblem(q);
    if (problem) throw new Error(`Question ${q.order_index + 1} ${problem}`);
  }

  const seenIds = new Set<string>();
  for (const q of questions) {
    if (seenIds.has(q.id)) {
      throw new Error(`Duplicate question ID: ${q.id}.`);
    }
    seenIds.add(q.id);
  }

  const packId = packIdFor(project);

  const exportQuestions = questions.map((q, index) => {
    const correctChoiceIndex = q.choices.indexOf(q.correct_answer);
    if (correctChoiceIndex === -1) {
      throw new Error(
        `Question ${q.order_index + 1} correct answer "${q.correct_answer}" is not one of its choices.`,
      );
    }
    const image = images.get(q.id);
    if (q.image_path && !image) {
      throw new Error(`Question ${q.order_index + 1} image could not be loaded.`);
    }
    return {
      id: `${packId}-q${index + 1}`,
      number: index + 1,
      prompt: q.question_text,
      choices: q.choices,
      correct_choice_index: correctChoiceIndex,
      explanation: q.explanation ?? "",
      ...(q.source_pdf_page != null ? { source_page: q.source_pdf_page } : {}),
      ...(image ? { image } : {}),
    };
  });

  const pack: Record<string, unknown> = {
    schema_version: "3",
    pack_id: packId,
    pack_version: packVersion,
    generated_at: generatedAt,
    minimum_app_version: "1.0.0",
    stream,
    subject: {
      slug: slugify(project.subject),
      title: project.subject,
    },
    paper: {
      year: project.exam_year,
      title: project.title,
      question_count: exportQuestions.length,
    },
    questions: exportQuestions,
  };

  pack.checksum = computeChecksum(pack);

  return pack;
}

/** Deterministic download name for an exported pack. */
export function packZipFilename(project: ExportProject): string {
  const stream = normalizeStream(project.stream);
  const round = project.exam_round ?? 1;
  return `${slugify(project.subject)}_${project.exam_year}_${stream}${round > 1 ? `_r${round}` : ""}.zip`;
}

/**
 * Wrap a signed pack into the single-entry ZIP the app imports.
 *
 * `date` fixes the entry's timestamp so the same pack always gives the same
 * bytes (release candidates, scripts/release-candidate.ts). ZIP timestamps
 * are local time, so a reproducible build also needs a fixed time zone; the
 * release script runs in UTC. Without `date` the entry gets the current time,
 * as before.
 */
export async function createPackZip(pack: Record<string, unknown>, date?: Date): Promise<Uint8Array> {
  const zip = new JSZip();
  zip.file(CONTENT_PACK_FILENAME, JSON.stringify(pack, null, 2), date ? { date } : undefined);
  return zip.generateAsync({ type: "nodebuffer" });
}
