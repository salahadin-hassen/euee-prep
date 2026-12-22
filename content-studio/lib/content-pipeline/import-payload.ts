/**
 * The payload import_source_paper() takes (migration 20261224000000). Built
 * only from a loaded, manifest-verified SourcePaper, so every value has a
 * known commit and file hash behind it.
 */
import type { SourcePaper } from "../content-source/paper.ts";

export interface ImportPayload {
  source_repository: string;
  commit_sha: string;
  manifest_sha256: string;
  paper: {
    paper_key: string;
    pack_id: string;
    title: string;
    year: number;
    subject: string;
    stream: string;
    question_file_path: string;
    question_file_sha256: string;
    content_sha256: string;
    rights_basis: string;
    provenance: Record<string, unknown>;
  };
  questions: {
    source_key: string;
    number: number;
    prompt: string;
    choices: string[];
    correct_choice_index: number | null;
    explanation: string;
    source_page: number | null;
    figure_sha256: string | null;
  }[];
}

export function buildImportPayload(paper: SourcePaper): ImportPayload {
  const prov = paper.provenance;
  return {
    source_repository: paper.repository,
    commit_sha: paper.commitSha,
    manifest_sha256: paper.manifestSha256,
    paper: {
      paper_key: paper.key,
      pack_id: paper.catalog.pack_id,
      title: paper.catalog.title,
      year: paper.catalog.year,
      subject: paper.catalog.subject_title,
      stream: paper.catalog.stream,
      question_file_path: paper.questionFile.path,
      question_file_sha256: paper.questionFile.sha256,
      content_sha256: paper.contentSha256,
      rights_basis: prov?.rights_basis ?? "",
      // A short, non-sensitive summary. The full record stays in the
      // content repository at this commit.
      provenance: {
        booklet_code: prov?.booklet_code ?? null,
        origin_verified: prov?.origin_verified ?? false,
        known_limits: paper.catalog.known_limits ?? null,
        source_scans: (prov?.source_scans ?? []).map((s) => ({ file: s.file, sha256: s.sha256 })),
        figures_withheld: paper.catalog.figures_withheld ?? [],
      },
    },
    questions: paper.questions.map((q) => ({
      source_key: q.sourceKey,
      number: q.number,
      prompt: q.prompt,
      choices: q.choices,
      correct_choice_index: q.correctChoiceIndex,
      explanation: q.explanation,
      source_page: q.sourcePage,
      figure_sha256: q.figure?.sha256 ?? null,
    })),
  };
}
