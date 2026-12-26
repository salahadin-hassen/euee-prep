/**
 * A finished paper as it leaves the private content repository: one question
 * file and its figures, dropped on the studio (docs/content-studio-architecture.md).
 *
 *   english-natural-2016.json   subject, stream and year are in the name
 *   q07.png                     the figure of question 7
 *
 * Side-effect free: reads, checks and builds. Publishing is lib/publish-pack.ts.
 */
import { FIGURE, parseQuestions, type SourceFigure, type SourceQuestion } from "./content-source/paper.ts";
import { checkQuestions, streamForFolder, subjectForFolder, type QualityIssue } from "./content-pipeline/quality.ts";
import { sourceRows } from "./content-pipeline/release-candidate.ts";
import { buildContentPack, packIdFor, type ContentPackStream } from "./export-pack.ts";
import { SUBJECTS_BY_STREAM } from "./subjects.ts";
import { MAX_EXAM_YEAR, MIN_EXAM_YEAR } from "./published-papers.ts";
import { MAX_IMPORT_BYTES } from "./upload-limits.ts";
import { sha256Hex } from "./content-source/snapshot.ts";

export interface PaperFile { name: string; bytes: Uint8Array }

export interface PaperIdentity {
  packId: string;
  subject: string;
  stream: ContentPackStream;
  year: number;
  /** 1 for the main sitting, 2 and up for a re-sit. */
  round: number;
}

/** A problem or a hint, with the number the student sees (null: about the whole paper). */
export interface PaperIssue { question: number | null; booklet: number | null; text: string }

export interface PaperBuild {
  identity: PaperIdentity;
  /** Empty when the paper may be published. */
  problems: PaperIssue[];
  /** Worth a look; they stop nothing. */
  hints: PaperIssue[];
  questions: SourceQuestion[];
}

/** Said to the person who dropped the files; the message is for them. */
export class PaperFileError extends Error {}

const PAPER_NAME = /^([a-z]+(?:-(?:natural|social))?)(?:-round([2-9]))?-([0-9]{4})\.json$/;

/** `maths-social-2015.json` is the social science Mathematics paper of 2015. */
export function identityFromName(name: string): PaperIdentity {
  const m = PAPER_NAME.exec(name);
  const wrong = () => new PaperFileError(`The name "${name.slice(0, 80)}" does not say which paper this is. Name it like physics-2016.json or english-natural-2016.json.`);
  if (!m) throw wrong();
  const [, folder, round, yearText] = m;
  const year = Number(yearText);
  if (year < MIN_EXAM_YEAR || year > MAX_EXAM_YEAR) throw new PaperFileError(`${year} is not an exam year. Years are Ethiopian, such as 2016.`);
  const subject = subjectForFolder(folder);
  const stream = streamForFolder(folder);
  // Shared subjects exist in both streams, so the name has to say which.
  const both = Object.values(SUBJECTS_BY_STREAM).every((list) => list.includes(subject));
  if (!SUBJECTS_BY_STREAM[stream].includes(subject) || both !== /-(natural|social)$/.test(folder)) throw wrong();
  const identity = { subject, stream, year, round: round ? Number(round) : 1 };
  return { ...identity, packId: packIdFor({ subject, stream, exam_year: year, exam_round: identity.round }) };
}

export function readPaperFiles(files: readonly PaperFile[]): PaperBuild {
  const papers = files.filter((f) => /\.json$/i.test(f.name));
  if (papers.length === 0) throw new PaperFileError("Add the paper's .json file. The pictures alone do not say which paper they belong to.");
  if (papers.length > 1) throw new PaperFileError("Add one paper at a time: there is more than one .json file here.");
  const [file] = papers;
  const identity = identityFromName(file.name);
  if (file.bytes.byteLength > MAX_IMPORT_BYTES) throw new PaperFileError("The question file is over 2 MB, far more than a paper needs.");

  let raw: unknown;
  try {
    raw = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(file.bytes));
  } catch {
    throw new PaperFileError(`${file.name} could not be read. Build the paper again and add the new file.`);
  }
  const list = (raw as { questions?: unknown } | null)?.questions;
  if (!Array.isArray(list) || list.length === 0) throw new PaperFileError(`${file.name} has no questions in it.`);

  const problems: PaperIssue[] = [];
  const whole = (text: string): PaperIssue => ({ question: null, booklet: null, text });
  if (Object.keys(raw as object).some((k) => k !== "questions")) problems.push(whole("The question file holds something besides questions."));

  const figures = new Map<number, SourceFigure>();
  for (const f of files) {
    if (f === file) continue;
    const m = FIGURE.exec(f.name);
    if (!m) {
      problems.push(whole(`${f.name.slice(0, 80)} is not part of a paper. Pictures are named after their question, such as q07.png.`));
      continue;
    }
    const number = Number(m[1]);
    if (figures.has(number)) problems.push(whole(`There are two pictures for booklet question ${number}.`));
    figures.set(number, { number, path: f.name, sha256: sha256Hex(f.bytes), bytes: f.bytes, nonStandardName: f.name !== `q${String(number).padStart(2, "0")}.png` });
  }

  const questions = parseQuestions(list as Record<string, unknown>[], figures, identity.packId);
  const used = new Set(questions.map((q) => q.number));
  for (const f of figures.values()) if (!used.has(f.number)) problems.push(whole(`${f.path} has no question ${f.number} to go with.`));

  const checked = checkQuestions(questions);
  const byKey = new Map(questions.map((q) => [q.sourceKey, q]));
  const issue = (i: QualityIssue): PaperIssue => {
    const q = i.sourceKey ? byKey.get(i.sourceKey) : undefined;
    // Keys (pack#number) mean nothing to a reader; the number does.
    const text = i.message.replaceAll(`${identity.packId}#`, "booklet question ");
    return { question: q ? q.position + 1 : null, booklet: q && q.number !== q.position + 1 ? q.number : null, text };
  };
  problems.push(...checked.errors.map(issue));
  return { identity, problems, hints: checked.warnings.map(issue), questions };
}

/** The title a paper gets when students do not have it yet. A correction keeps the title it has. */
export function defaultTitle({ subject, year, round }: PaperIdentity): string {
  return `EUEE ${subject} ${year}${round > 1 ? ` (round ${round})` : ""}`;
}

/** The pack students would get. Only for a paper without problems. */
export function buildPaperPack(build: PaperBuild, title: string | null, version?: string): Record<string, unknown> {
  if (build.problems.length > 0) throw new PaperFileError("The paper still has problems to fix.");
  const { subject, stream, year, round, packId } = build.identity;
  const { project, questions, images } = sourceRows({
    key: packId,
    catalog: { title: title ?? defaultTitle(build.identity), year, subject_title: subject, stream },
    questions: build.questions,
    round,
  });
  return buildContentPack(project, questions, undefined, images, version);
}
