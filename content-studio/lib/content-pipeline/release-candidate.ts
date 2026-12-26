/**
 * Release candidates (docs/content-pipeline.md, "Release candidates").
 *
 * A release candidate is the set of student packs a pinned commit of the
 * content repository would produce, built with the studio's own exporter so
 * the format is exactly what the app imports. It is an artifact to inspect and
 * compare. Building one publishes nothing, writes nothing to Supabase, and
 * changes no rights status; the sidecar manifest records whether each paper
 * could be distributed, and today the answer is no for every paper.
 *
 * review_basis is "source_only": the questions are taken as they are in the
 * repository, as the 52 live packs were. A candidate built from studio-
 * reviewed papers would go through the normal publish flow instead.
 */
import { buildContentPack, createPackZip, packZipFilename, type ExportProject, type ExportQuestion } from "../export-pack.ts";
import { computeChecksum } from "../checksum.ts";
import { FIRST_PACK_VERSION, nextPackVersion, packContentFingerprint } from "../pack-versioning.ts";
import type { SourceSnapshot } from "../content-source/snapshot.ts";
import { loadSourcePaper, type SourcePaper, type SourceQuestion } from "../content-source/paper.ts";
import { sha256Hex } from "../content-source/snapshot.ts";
import { checkSourcePaper, type QualityReport } from "./quality.ts";
import { distributionEligibility, type Eligibility } from "./rights.ts";

export const RELEASE_MANIFEST_FORMAT = "euee-release-candidate/1";

export interface PublishedPack {
  pack_version: string;
  fingerprint: string | null;
  /** Question ids that have a figure in the published pack. */
  image_ids?: readonly string[];
}

/** Question ids of a pack that carry a figure. */
export function packImageIds(pack: Record<string, unknown>): string[] {
  const questions = Array.isArray(pack.questions) ? (pack.questions as { id?: unknown; image?: unknown }[]) : [];
  return questions.filter((q) => typeof q.image === "string" && q.image).map((q) => String(q.id));
}

export interface ReleasePaper {
  paper_key: string;
  pack_id: string;
  title: string;
  status: "built" | "skipped";
  skip_reason?: string;
  pack_version?: string;
  /** How the version was chosen. */
  version_basis?: "compared_with_published" | "catalog_not_compared" | "first_version";
  question_count: number;
  figures: number;
  figures_withheld: number[];
  zip?: { file: string; sha256: string; size_bytes: number };
  pack_checksum?: string;
  content_fingerprint?: string;
  /** Against the published pack, when one was given to compare with. */
  published?: {
    pack_version: string;
    same_content: boolean | null;
    /** Figures this candidate has that the published pack lacks, and the reverse. */
    figures_added: string[];
    figures_lost: string[];
  } | null;
  quality: { errors: string[]; warnings: Record<string, number> };
  rights_basis: string | null;
  distribution: Eligibility;
  known_limits: string | null;
}

export interface BuiltPaper {
  result: ReleasePaper;
  zipBytes: Uint8Array | null;
  pack: Record<string, unknown> | null;
}

/** The exporter's rows for a source paper, in file order (as tools/pack.ts did for the live packs). */
export function sourceRows(paper: { key: string; catalog: Pick<SourcePaper["catalog"], "title" | "year" | "subject_title" | "stream">; questions: SourceQuestion[]; round?: number }): { project: ExportProject; questions: ExportQuestion[]; images: Map<string, string> } {
  const images = new Map<string, string>();
  const questions: ExportQuestion[] = paper.questions.map((q, i) => {
    const id = `q${i + 1}`;
    if (q.figure) images.set(id, `data:image/png;base64,${Buffer.from(q.figure.bytes).toString("base64")}`);
    return {
      id,
      order_index: i,
      question_text: q.prompt,
      choices: q.choices,
      correct_answer: q.correctChoiceIndex === null ? "" : q.choices[q.correctChoiceIndex] ?? "",
      explanation: q.explanation,
      explanation_draft: null,
      source_pdf_page: q.sourcePage,
      // Source only: these rows were not reviewed in the studio. The
      // exporter requires the fields; the manifest says review_basis.
      status: "verified",
      verified_by: "source-only",
      verified_at: "source-only",
      image_path: q.figure ? q.figure.path : null,
    };
  });
  const project: ExportProject = {
    id: paper.key,
    title: paper.catalog.title,
    exam_year: paper.catalog.year,
    subject: paper.catalog.subject_title,
    stream: paper.catalog.stream,
    status: "approved",
    exam_round: paper.round ?? 1,
  };
  return { project, questions, images };
}

function countByCode(report: QualityReport): Record<string, number> {
  const out: Record<string, number> = {};
  for (const w of report.warnings) out[w.code] = (out[w.code] ?? 0) + 1;
  return Object.fromEntries(Object.entries(out).sort(([a], [b]) => a.localeCompare(b)));
}

export interface BuildOptions {
  /** ISO time used as generated_at and as the ZIP entry date: the commit time. */
  generatedAt: string;
  /** Published packs by pack_id, to choose versions and report differences. */
  published?: ReadonlyMap<string, PublishedPack>;
  /** pack_ids already taken by an earlier paper in this candidate. */
  takenPackIds?: Set<string>;
}

export async function buildReleasePaper(snapshot: SourceSnapshot, paperKey: string, options: BuildOptions): Promise<BuiltPaper> {
  const paper = await loadSourcePaper(snapshot, paperKey);
  const report = checkSourcePaper(paper);
  const catalog = paper.catalog;
  const result: ReleasePaper = {
    paper_key: paper.key,
    pack_id: catalog.pack_id,
    title: catalog.title,
    status: "skipped",
    question_count: paper.questions.length,
    figures: paper.questions.filter((q) => q.figure).length,
    figures_withheld: catalog.figures_withheld,
    quality: { errors: report.errors.map((e) => `${e.sourceKey ? `${e.sourceKey}: ` : ""}${e.code}: ${e.message}`), warnings: countByCode(report) },
    rights_basis: paper.provenance?.rights_basis ?? null,
    distribution: distributionEligibility(paper.provenance?.rights_basis),
    known_limits: catalog.known_limits,
  };
  const skip = (reason: string): BuiltPaper => ({ result: { ...result, skip_reason: reason }, zipBytes: null, pack: null });

  if (report.errors.length > 0) return skip("quality errors");
  if (catalog.pack_id_collision) return skip(`pack ID collides with ${catalog.pack_id_collision}; needs a founder decision (docs/content-pipeline.md)`);
  if (options.takenPackIds?.has(catalog.pack_id)) return skip("pack ID already used by another paper in this candidate");

  const { project, questions, images } = sourceRows(paper);
  let pack = buildContentPack(project, questions, options.generatedAt, images, FIRST_PACK_VERSION);
  if (pack.pack_id !== catalog.pack_id) return skip(`exporter pack ID ${String(pack.pack_id)} does not match the catalog`);
  const fingerprint = packContentFingerprint(pack);

  const published = options.published?.get(catalog.pack_id) ?? null;
  let version = FIRST_PACK_VERSION;
  let basis: ReleasePaper["version_basis"] = "first_version";
  if (published) {
    version = nextPackVersion({ version: published.pack_version, fingerprint: published.fingerprint }, fingerprint).version;
    basis = "compared_with_published";
  } else if (catalog.published) {
    version = catalog.published.pack_version;
    basis = "catalog_not_compared";
  }
  if (version !== FIRST_PACK_VERSION) pack = buildContentPack(project, questions, options.generatedAt, images, version);

  const { checksum, ...unsigned } = pack;
  if (computeChecksum(unsigned) !== checksum) throw new Error(`${paper.key}: pack checksum does not verify`);

  const zipBytes = await createPackZip(pack, new Date(options.generatedAt));
  options.takenPackIds?.add(catalog.pack_id);
  const file = `${catalog.pack_id}-${version}-${packZipFilename(project)}`;
  return {
    result: {
      ...result,
      status: "built",
      pack_version: version,
      version_basis: basis,
      zip: { file, sha256: sha256Hex(zipBytes), size_bytes: zipBytes.byteLength },
      pack_checksum: String(checksum),
      content_fingerprint: fingerprint,
      published: published ? comparePublished(published, pack, fingerprint) : null,
    },
    zipBytes,
    pack,
  };
}

function comparePublished(published: PublishedPack, pack: Record<string, unknown>, fingerprint: string): NonNullable<ReleasePaper["published"]> {
  const mine = new Set(packImageIds(pack));
  const theirs = new Set(published.image_ids ?? []);
  return {
    pack_version: published.pack_version,
    same_content: published.fingerprint === null ? null : published.fingerprint === fingerprint,
    figures_added: [...mine].filter((id) => !theirs.has(id)),
    figures_lost: published.image_ids ? [...theirs].filter((id) => !mine.has(id)) : [],
  };
}

export interface ReleaseManifest {
  format: typeof RELEASE_MANIFEST_FORMAT;
  source: { repository: string; commit_sha: string; manifest_sha256: string; commit_time: string };
  builder: { app_commit: string | null; app_tree_clean: boolean | null; exporter: string };
  review_basis: "source_only";
  distribution_eligible: boolean;
  pack_validation: { tool: string; passed: boolean | null };
  totals: { papers: number; built: number; skipped: number; questions_built: number; questions_in_source: number };
  papers: ReleasePaper[];
}

export function releaseManifest(
  snapshot: SourceSnapshot,
  generatedAt: string,
  papers: ReleasePaper[],
  builder: ReleaseManifest["builder"],
  validationPassed: boolean | null,
): ReleaseManifest {
  const built = papers.filter((p) => p.status === "built");
  return {
    format: RELEASE_MANIFEST_FORMAT,
    source: { repository: snapshot.repository, commit_sha: snapshot.commitSha, manifest_sha256: snapshot.manifestSha256, commit_time: generatedAt },
    builder,
    review_basis: "source_only",
    distribution_eligible: built.length > 0 && built.every((p) => p.distribution.eligible),
    pack_validation: { tool: "tools/content_pipeline/validate_pack.py", passed: validationPassed },
    totals: {
      papers: papers.length,
      built: built.length,
      skipped: papers.length - built.length,
      questions_built: built.reduce((n, p) => n + p.question_count, 0),
      questions_in_source: papers.reduce((n, p) => n + p.question_count, 0),
    },
    papers,
  };
}

/** The human report written next to the manifest. No question text. */
export function releaseReport(m: ReleaseManifest): string {
  const lines: string[] = [];
  lines.push(`# Release candidate ${m.source.commit_sha.slice(0, 12)}`, "");
  lines.push(`Source: ${m.source.repository} at ${m.source.commit_sha} (committed ${m.source.commit_time}).`);
  lines.push(`Built with ${m.builder.exporter} at app commit ${m.builder.app_commit ?? "unknown"}${m.builder.app_tree_clean === false ? " (uncommitted changes)" : ""}.`, "");
  lines.push("This candidate is not published and must not be distributed as it stands:", "");
  lines.push(`- Review basis: ${m.review_basis}. The questions are as they are in the repository; nobody reviewed them in the studio for this build.`);
  lines.push(`- Distribution eligible: ${m.distribution_eligible ? "yes" : "no"}. ${m.distribution_eligible ? "" : "Every rights basis must allow distribution, or have a documented exception."}`);
  lines.push(`- Pack validation (${m.pack_validation.tool}): ${m.pack_validation.passed === null ? "not run" : m.pack_validation.passed ? "passed" : "FAILED"}.`, "");
  lines.push(`Papers: ${m.totals.papers}; built ${m.totals.built} (${m.totals.questions_built} questions); skipped ${m.totals.skipped}. Questions in the source: ${m.totals.questions_in_source}.`, "");

  const skipped = m.papers.filter((p) => p.status === "skipped");
  if (skipped.length) {
    lines.push("## Skipped", "");
    for (const p of skipped) lines.push(`- ${p.paper_key} (${p.question_count} questions): ${p.skip_reason}`);
    lines.push("");
  }
  const compared = m.papers.filter((p) => p.published);
  if (compared.length) {
    const changed = compared.filter((p) => p.published?.same_content === false);
    lines.push("## Against the published packs", "");
    lines.push(`${compared.length} compared; ${compared.length - changed.length} have the same content; ${changed.length} differ.`, "");
    for (const p of changed) {
      const c = p.published!;
      const figures = [
        c.figures_added.length ? `adds figures the published pack lacks (${c.figures_added.join(", ")})` : null,
        c.figures_lost.length ? `LOSES figures the published pack has (${c.figures_lost.join(", ")}); do not publish it over the live pack` : null,
      ].filter(Boolean).join("; ");
      lines.push(`- ${p.pack_id}: published ${c.pack_version}, this candidate would be ${p.pack_version}${figures ? `; ${figures}` : ""}.`);
    }
    lines.push("");
  }
  lines.push("## Papers", "", "| Paper | Pack | Version | Questions | Figures | Withheld | Rights | Warnings |", "|---|---|---|---|---|---|---|---|");
  for (const p of m.papers) {
    const warnings = Object.entries(p.quality.warnings).filter(([c]) => c !== "origin_unverified").map(([c, n]) => `${c} ${n}`).join(", ") || "none";
    lines.push(`| ${p.paper_key} | ${p.pack_id} | ${p.pack_version ?? "skipped"} | ${p.question_count} | ${p.figures} | ${p.figures_withheld.join(" ") || "none"} | ${p.rights_basis ?? "none"} | ${warnings} |`);
  }
  lines.push("", "Every paper also carries origin_unverified: no paper's origin has been verified.");
  const limits = m.papers.filter((p) => p.known_limits);
  if (limits.length) {
    lines.push("", "## Known limits recorded in the catalog", "");
    for (const p of limits) lines.push(`- ${p.paper_key}: ${p.known_limits}`);
  }
  return lines.join("\n") + "\n";
}
