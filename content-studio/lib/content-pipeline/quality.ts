/**
 * Quality gates for a source paper, run before import and before a release
 * candidate (docs/content-pipeline.md).
 *
 * Errors block. Warnings need a person to look. Neither can establish that a
 * question, answer or explanation is correct: a person has to read it.
 */
import { packIdFor } from "../export-pack.ts";
import type { SourcePaper, SourceQuestion } from "../content-source/paper.ts";

export type IssueSeverity = "error" | "warning";

export interface QualityIssue {
  severity: IssueSeverity;
  code: string;
  message: string;
  sourceKey?: string;
}

export interface QualityReport {
  paperKey: string;
  errors: QualityIssue[];
  warnings: QualityIssue[];
  summary: {
    questions: number;
    figures: number;
    figuresWithheld: number[];
    numberingGaps: number[];
  };
}

const PNG_SIGNATURE = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
const MAX_FIGURE_BYTES = 400 * 1024;
const FIGURE_WORDS = /\b(figure|diagram|graph|the map|map below|table below|the table|circuit shown|shown (below|above|in))\b/i;
const LETTER_REFERENCE = /\b(?:both|only|neither|either)?\s*\(?([A-D])\)?\s*(?:and|or|&|,|nor)\s*\(?([A-D])\)?(?:\s*(?:and|,)\s*\(?([A-D])\)?)?/;
const ABOVE = /\b(all|none) of the (above|options|choices)\b/i;

export function streamForFolder(folder: string): "natural_science" | "social_science" {
  return folder.endsWith("social") || ["economics", "geography", "history"].includes(folder) ? "social_science" : "natural_science";
}

export function subjectForFolder(folder: string): string {
  const base = folder.split("-")[0];
  return ({ maths: "Mathematics", sat: "SAT", english: "English" } as Record<string, string>)[base]
    ?? base.charAt(0).toUpperCase() + base.slice(1);
}

/**
 * The question itself, without a shared reading passage: the text after
 * "Question: " when the prompt has that marker, otherwise its last paragraph.
 */
function questionPart(prompt: string): string {
  const at = prompt.lastIndexOf("\n\nQuestion: ");
  if (at >= 0) return prompt.slice(at + 12);
  const paragraph = prompt.lastIndexOf("\n\n");
  return paragraph >= 0 ? prompt.slice(paragraph + 2) : prompt;
}

function normalize(text: string): string {
  return text.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

/** Case and spacing only: punctuation and signs matter (2x+1 is not 2x-1). */
function caseless(text: string): string {
  return text.toLowerCase().replace(/\s+/g, " ").replace(/\.$/, "").trim();
}

function shingles(text: string): Set<string> {
  const words = normalize(text).split(" ").filter(Boolean);
  const out = new Set<string>();
  for (let i = 0; i + 2 < words.length; i++) out.add(`${words[i]} ${words[i + 1]} ${words[i + 2]}`);
  return out;
}

function jaccard(a: Set<string>, b: Set<string>): number {
  if (a.size === 0 || b.size === 0) return 0;
  let common = 0;
  for (const s of a) if (b.has(s)) common++;
  return common / (a.size + b.size - common);
}

/** Everything that can be said about the questions alone, wherever the file came from. */
export function checkQuestions(questions: readonly SourceQuestion[], withheld: readonly number[] = []): { errors: QualityIssue[]; warnings: QualityIssue[]; numbers: number[] } {
  const errors: QualityIssue[] = [];
  const warnings: QualityIssue[] = [];
  const err = (code: string, message: string, sourceKey?: string) => errors.push({ severity: "error", code, message, sourceKey });
  const warn = (code: string, message: string, sourceKey?: string) => warnings.push({ severity: "warning", code, message, sourceKey });
  const seen = new Map<number, string>();
  let previous = 0;
  const numbers: number[] = [];
  const exact = new Map<string, string>();
  for (const q of questions) {
    const at = q.sourceKey;
    if (q.extraKeys.length) err("unknown_field", `Unknown field(s) ${q.extraKeys.join(", ")}; the question format must not change.`, at);
    if (q.number < 1) {
      err("bad_number", `Question at position ${q.position + 1} has no valid number.`);
      continue;
    }
    if (seen.has(q.number)) err("duplicate_id", `Question number ${q.number} appears twice.`, at);
    seen.set(q.number, at);
    if (q.number <= previous) err("numbering_order", `Question ${q.number} comes after ${previous}.`, at);
    previous = Math.max(previous, q.number);
    numbers.push(q.number);
    if (!q.prompt.trim()) err("empty_prompt", "Empty question text.", at);
    if (q.choices.length !== 4 || q.choices.some((c) => !c.trim())) err("bad_choices", "A question needs four non-empty choices.", at);
    else if (new Set(q.choices).size !== 4) err("bad_choices", "Two choices are identical.", at);
    else if (new Set(q.choices.map(caseless)).size !== 4) warn("similar_choices", "Two choices differ only in case or spacing.", at);
    if (q.correctChoiceIndex === null) err("missing_answer", "No answer is given.", at);
    else if (q.correctChoiceIndex < 0 || q.correctChoiceIndex > 3) err("bad_answer", "The answer index is not 0-3.", at);
    if (!q.explanation.trim()) err("missing_explanation", "No explanation is given.", at);
    if (q.sourcePage === null || q.sourcePage < 1) warn("missing_source_page", "No source page is recorded.", at);

    q.choices.forEach((choice, i) => {
      const m = LETTER_REFERENCE.exec(choice);
      if (m) {
        const letters = [m[1], m[2], m[3]].filter(Boolean).map((l) => "ABCD".indexOf(l!));
        if (letters.some((l) => l >= i)) {
          warn("option_reference", `Choice ${"ABCD"[i]} ("${choice.slice(0, 40)}") refers to an option that is not before it.`, at);
        }
      }
      if (ABOVE.test(choice) && i !== 3) warn("option_reference", `Choice ${"ABCD"[i]} says "of the above" but is not the last choice.`, at);
    });

    const fingerprint = normalize(q.prompt) + "|" + q.choices.map(normalize).sort().join("|");
    const twin = exact.get(fingerprint);
    if (twin) warn("duplicate_question", `Same question and choices as ${twin}.`, at);
    else exact.set(fingerprint, at);

    if (q.figure) {
      const head = q.figure.bytes.slice(0, 8);
      if (!PNG_SIGNATURE.every((b, i) => head[i] === b)) err("bad_figure", `${q.figure.path} is not a PNG file.`, at);
      if (q.figure.bytes.byteLength > MAX_FIGURE_BYTES) err("bad_figure", `${q.figure.path} is too large for a drawn figure.`, at);
      if (q.figure.nonStandardName) {
        warn("figure_name", `${q.figure.path} is not named q${String(q.number).padStart(2, "0")}.png; the import attaches it by number, but the source build tools would skip it.`, at);
      }
    } else if (withheld.includes(q.number)) {
      warn("figure_withheld", "This question's figure is withheld from the repository (derived from an exam scan). It needs a redrawn figure before release.", at);
    } else if (FIGURE_WORDS.test(questionPart(q.prompt))) {
      warn("possible_missing_figure", "The question mentions a figure, diagram, graph, map or table, but has no figure.", at);
    }
  }

  // Similar (not identical) questions, within this paper: the question and
  // its choices together, so a shared instruction ("Choose the word closest
  // in meaning ...") with different words is not reported.
  const parts = questions.map((q) => ({
    key: q.sourceKey,
    set: shingles(`${questionPart(q.prompt)} ${[...q.choices].sort().join(" ")}`),
  }));
  for (let i = 0; i < parts.length; i++) {
    if (parts[i].set.size < 6) continue;
    for (let j = i + 1; j < parts.length; j++) {
      const score = jaccard(parts[i].set, parts[j].set);
      if (score >= 0.8 && score < 1) warn("similar_questions", `Very similar to ${parts[j].key} (${Math.round(score * 100)}% of phrases shared).`, parts[i].key);
    }
  }
  return { errors, warnings, numbers };
}

export function checkSourcePaper(paper: SourcePaper): QualityReport {
  const errors: QualityIssue[] = [];
  const warnings: QualityIssue[] = [];
  const err = (code: string, message: string, sourceKey?: string) => errors.push({ severity: "error", code, message, sourceKey });
  const warn = (code: string, message: string, sourceKey?: string) => warnings.push({ severity: "warning", code, message, sourceKey });
  const { catalog, key } = paper;
  const [yearText, folder] = key.split("/");
  const year = Number(yearText);

  for (const problem of paper.parseProblems) err("file_format", problem);

  // Metadata: the catalog must agree with the folder rules and the file.
  if (catalog.year !== year || catalog.folder !== folder) err("metadata_mismatch", "Catalog year or folder does not match the paper key.");
  const stream = streamForFolder(folder);
  if (catalog.stream !== stream) err("metadata_mismatch", `Catalog stream ${catalog.stream} does not follow the folder rule (${stream}).`);
  const subject = subjectForFolder(folder);
  if (catalog.subject_title !== subject || catalog.subject_slug !== subject.toLowerCase()) {
    err("metadata_mismatch", `Catalog subject ${catalog.subject_title} does not follow the folder rule (${subject}).`);
  }
  let expectedPackId: string | null = null;
  try {
    expectedPackId = packIdFor({ subject: catalog.subject_title, exam_year: catalog.year, stream: catalog.stream });
  } catch {
    err("metadata_mismatch", "Catalog stream is not a known stream.");
  }
  if (expectedPackId && catalog.pack_id !== expectedPackId) err("metadata_mismatch", `Catalog pack id ${catalog.pack_id} is not ${expectedPackId}.`);
  if (catalog.pack_id_collision) {
    warn("pack_id_collision", `Pack id ${catalog.pack_id} is also used by ${catalog.pack_id_collision}; this paper cannot be published under it. Decide its exam round first.`);
  }
  if (catalog.question_file !== paper.questionFile.path) err("metadata_mismatch", "Catalog question file path does not match.");
  if (catalog.question_count !== paper.questions.length) {
    err("metadata_mismatch", `Catalog says ${catalog.question_count} questions; the file has ${paper.questions.length}.`);
  }

  // Provenance and rights.
  const prov = paper.provenance;
  if (!prov) {
    err("missing_provenance", "No provenance record for this paper.");
  } else {
    if (!prov.rights_basis) err("missing_provenance", "The provenance record has no rights basis.");
    if (prov.source_scans?.some((s) => s.held_in_git !== false)) err("provenance_scan", "A source scan is marked as held in Git.");
    if (!prov.origin_verified) warn("origin_unverified", "The origin of the source scan is not verified.");
  }

  const checked = checkQuestions(paper.questions, catalog.figures_withheld ?? []);
  errors.push(...checked.errors);
  warnings.push(...checked.warnings);
  const numbers = checked.numbers;

  for (const f of paper.orphanFigures) err("orphan_figure", `${f.path} has no question ${f.number}.`);
  const figureNumbers = paper.questions.filter((q) => q.figure).map((q) => q.number).sort((a, b) => a - b);
  const catalogFigures = [...(catalog.figures ?? [])].sort((a, b) => a - b);
  if (JSON.stringify(figureNumbers) !== JSON.stringify(catalogFigures)) {
    err("metadata_mismatch", "The catalog's figure list does not match the figure files.");
  }

  const gaps: number[] = [];
  if (numbers.length) {
    const have = new Set(numbers);
    for (let n = 1; n <= Math.max(...numbers); n++) if (!have.has(n)) gaps.push(n);
  }
  if (gaps.length) {
    const shown = gaps.length > 12 ? `${gaps.slice(0, 12).join(", ")} and ${gaps.length - 12} more` : gaps.join(", ");
    warn("numbering_gap", `No question ${shown}.${catalog.known_limits ? ` Known limit: ${catalog.known_limits}` : " Not explained in the catalog's known limits."}`);
  }
  if (catalog.first_number !== (numbers[0] ?? null) || catalog.last_number !== (numbers.at(-1) ?? null)) {
    err("metadata_mismatch", "Catalog first or last question number does not match the file.");
  }

  return {
    paperKey: key,
    errors,
    warnings,
    summary: {
      questions: paper.questions.length,
      figures: figureNumbers.length,
      figuresWithheld: catalog.figures_withheld ?? [],
      numberingGaps: gaps,
    },
  };
}
