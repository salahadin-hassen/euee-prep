/**
 * One paper of a source snapshot: its catalog entry, provenance, question
 * file and figures, each read through the manifest check.
 *
 * Question identity is the booklet number: `<year>/<folder>#<number>`. The
 * array order of the question file is kept as the import order, and an
 * uploaded paper file (lib/paper-files.ts) is read the same way.
 */
import { ContentSourceError } from "./errors.ts";
import { sha256Hex, type CatalogPaper, type PaperProvenance, type SourceSnapshot } from "./snapshot.ts";

export interface SourceFigure {
  number: number;
  path: string;
  sha256: string;
  bytes: Uint8Array;
  /** True when the file name is not the zero-padded qNN.png the exporter expects. */
  nonStandardName: boolean;
}

export interface SourceQuestion {
  sourceKey: string;
  number: number;
  /** 0-based position in the question file. */
  position: number;
  prompt: string;
  choices: string[];
  correctChoiceIndex: number | null;
  explanation: string;
  sourcePage: number | null;
  figure: SourceFigure | null;
  /** Unknown keys in this question object (the format has none). */
  extraKeys: string[];
}

export interface SourcePaper {
  repository: string;
  commitSha: string;
  manifestSha256: string;
  key: string;
  catalog: CatalogPaper;
  provenance: PaperProvenance | null;
  questionFile: { path: string; sha256: string };
  /** SHA-256 over the questions as imported: the paper's content version. */
  contentSha256: string;
  questions: SourceQuestion[];
  /** Figures whose number matches no question. */
  orphanFigures: SourceFigure[];
  /** Raw problems found while parsing, reported by the quality gate. */
  parseProblems: string[];
}

const PAPER_KEY = /^[0-9]{4}\/[a-z0-9]+(-[a-z0-9]+)*$/;
const QUESTION_KEYS = new Set(["number", "prompt", "choices", "correct_choice_index", "explanation", "source_page"]);
/** A figure's file name: q07.png belongs to question 7. */
export const FIGURE = /^q([0-9]{1,3})\.png$/;

export function assertPaperKey(key: string): string {
  if (typeof key !== "string" || !PAPER_KEY.test(key)) {
    throw new ContentSourceError("invalid_request", "A paper is named <year>/<folder>, e.g. 2016/physics.");
  }
  return key;
}

/** The questions of a paper file, each with the figure that carries its booklet number. */
export function parseQuestions(list: readonly Record<string, unknown>[], figures: ReadonlyMap<number, SourceFigure>, paperKey: string): SourceQuestion[] {
  return list.map((q, position) => {
    const number = typeof q?.number === "number" && Number.isInteger(q.number) ? q.number : -1;
    const choices = Array.isArray(q?.choices) ? q.choices.map((c: unknown) => (typeof c === "string" ? c : "")) : [];
    const answer = q?.correct_choice_index;
    return {
      sourceKey: `${paperKey}#${number}`,
      number,
      position,
      prompt: typeof q?.prompt === "string" ? q.prompt : "",
      choices,
      correctChoiceIndex: typeof answer === "number" && Number.isInteger(answer) ? answer : null,
      explanation: typeof q?.explanation === "string" ? q.explanation : "",
      sourcePage: typeof q?.source_page === "number" && Number.isInteger(q.source_page) ? q.source_page : null,
      figure: figures.get(number) ?? null,
      extraKeys: q && typeof q === "object" ? Object.keys(q).filter((k) => !QUESTION_KEYS.has(k)) : [],
    };
  });
}

export async function loadSourcePaper(snapshot: SourceSnapshot, paperKey: string): Promise<SourcePaper> {
  assertPaperKey(paperKey);
  const catalog = snapshot.papers.find((p) => p.paper_key === paperKey);
  if (!catalog) throw new ContentSourceError("not_found", `No paper ${paperKey} in the catalog at this commit.`);
  const [year, folder] = paperKey.split("/");
  const path = `papers/${year}/${folder}/${folder}-${year}.json`;
  const bytes = await snapshot.readVerified(path);
  const problems: string[] = [];
  let raw: unknown;
  try {
    raw = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
  } catch {
    throw new ContentSourceError("integrity", `${path} is not valid UTF-8 JSON.`);
  }
  const list = (raw as { questions?: unknown })?.questions;
  if (!Array.isArray(list)) throw new ContentSourceError("integrity", `${path} has no questions array.`);
  if (Object.keys(raw as object).some((k) => k !== "questions")) problems.push(`${path}: unexpected top-level keys`);

  // Figures: every manifest entry papers/<year>/<folder>/qN.png.
  const figures = new Map<number, SourceFigure>();
  const prefix = `papers/${year}/${folder}/`;
  for (const entry of snapshot.manifest.values()) {
    if (!entry.path.startsWith(prefix)) continue;
    const m = FIGURE.exec(entry.path.slice(prefix.length));
    if (!m) continue;
    const number = Number(m[1]);
    const figureBytes = await snapshot.readVerified(entry.path);
    if (figures.has(number)) problems.push(`${entry.path}: a second figure for question ${number}`);
    figures.set(number, {
      number,
      path: entry.path,
      sha256: entry.sha256,
      bytes: figureBytes,
      nonStandardName: entry.path.slice(prefix.length) !== `q${String(number).padStart(2, "0")}.png`,
    });
  }

  const questions = parseQuestions(list, figures, paperKey);
  const used = new Set(questions.map((q) => q.number));
  const orphanFigures = [...figures.values()].filter((f) => !used.has(f.number));

  const contentSha256 = sha256Hex(JSON.stringify(questions.map((q) => [
    q.sourceKey, q.prompt, q.choices, q.correctChoiceIndex, q.explanation, q.sourcePage, q.figure?.sha256 ?? null,
  ])));

  return {
    repository: snapshot.repository,
    commitSha: snapshot.commitSha,
    manifestSha256: snapshot.manifestSha256,
    key: paperKey,
    catalog,
    provenance: snapshot.provenance.get(paperKey) ?? null,
    questionFile: { path, sha256: sha256Hex(bytes) },
    contentSha256,
    questions,
    orphanFigures,
    parseProblems: problems,
  };
}
