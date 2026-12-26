/** What a corrected paper changes for students who already have it. */

export interface PackQuestion {
  id: string;
  number: number;
  prompt: string;
  choices: string[];
  correct_choice_index: number;
  explanation: string;
  source_page?: number;
  image?: string;
}

export const packQuestions = (pack: Record<string, unknown>) => pack.questions as PackQuestion[];

export type ChangedPart = "question" | "choices" | "answer" | "explanation" | "picture" | "page";

export interface QuestionChange {
  number: number;
  /** Null for a question added at the end. */
  before: PackQuestion | null;
  after: PackQuestion;
  parts: ChangedPart[];
}

export interface PaperChanges {
  changed: QuestionChange[];
  same: number;
  /** Why this must not replace the published paper, or null. */
  refusal: string | null;
}

const identity = (q: PackQuestion) => JSON.stringify([q.prompt, q.choices, q.image ?? null]);

function changedParts(a: PackQuestion, b: PackQuestion): ChangedPart[] {
  const parts: ChangedPart[] = [];
  if (a.prompt !== b.prompt) parts.push("question");
  if (JSON.stringify(a.choices) !== JSON.stringify(b.choices)) parts.push("choices");
  if (a.choices[a.correct_choice_index] !== b.choices[b.correct_choice_index] || a.correct_choice_index !== b.correct_choice_index) parts.push("answer");
  if (a.explanation !== b.explanation) parts.push("explanation");
  if ((a.image ?? null) !== (b.image ?? null)) parts.push("picture");
  if ((a.source_page ?? null) !== (b.source_page ?? null)) parts.push("page");
  return parts;
}

/**
 * Question ids are positions (`<pack>-q7`), and the answers and saved
 * questions on students' phones follow them. So a published question may be
 * corrected where it stands and new ones may follow the last, but nothing may
 * be taken out or moved.
 */
export function comparePapers(live: readonly PackQuestion[], next: readonly PackQuestion[]): PaperChanges {
  const changed: QuestionChange[] = [];
  next.forEach((after, i) => {
    const before = live[i] ?? null;
    const parts = before ? changedParts(before, after) : [];
    if (!before || parts.length > 0) changed.push({ number: i + 1, before, after, parts });
  });
  const result = (refusal: string | null): PaperChanges => ({ changed, same: next.length - changed.length, refusal });

  if (next.length < live.length) {
    return result(`Students have ${live.length} questions and this file has ${next.length}. Taking questions out would attach students' saved answers to the wrong ones. Correct a bad question in place instead.`);
  }
  const places = new Map<string, number[]>();
  next.forEach((q, i) => places.set(identity(q), [...(places.get(identity(q)) ?? []), i]));
  const moved = live.findIndex((q, i) => {
    const at = places.get(identity(q));
    return identity(next[i]) !== identity(q) && at !== undefined && at.some((j) => !live[j] || identity(live[j]) !== identity(q));
  });
  if (moved >= 0) {
    const to = places.get(identity(live[moved]))!.find((j) => j !== moved)!;
    return result(`Question ${moved + 1} is now question ${to + 1}. Students' saved answers follow the position, so keep the order and add new questions at the end.`);
  }
  return result(null);
}
