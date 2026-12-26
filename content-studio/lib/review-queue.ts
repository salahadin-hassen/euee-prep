/** Which question a reviewer sees, kept free of Next.js so tests can run it. */

export interface QueueQuestion {
  id: string;
  order_index: number;
  status: string;
}

export interface QueueScope {
  start_order_index: number | null;
  end_order_index: number | null;
}

export function inScope(question: { order_index: number }, scope: QueueScope | null): boolean {
  if (!scope) return true;
  return (scope.start_order_index === null || question.order_index >= scope.start_order_index)
    && (scope.end_order_index === null || question.order_index <= scope.end_order_index);
}

/**
 * The next question to work on after the one at `after`: the following
 * unchecked question, wrapping round to the start. Flagged questions come back
 * only when nothing else is left, so "Flag & skip" really skips.
 */
export function nextQuestion<T extends QueueQuestion>(questions: readonly T[], after: number | null): T | null {
  const from = after ?? -1;
  const pick = (list: T[]) => list.find((q) => q.order_index > from) ?? list[0] ?? null;
  return pick(questions.filter((q) => q.status !== "verified" && q.status !== "flagged"))
    ?? pick(questions.filter((q) => q.status === "flagged"));
}

/** `?q=` and `?after=` hold question numbers as people count them, from 1. */
export function questionNumber(raw: string | undefined): number | null {
  return raw && /^[1-9]\d{0,4}$/.test(raw) ? Number(raw) - 1 : null;
}

/** The review page to open after finishing the question at `orderIndex`. */
export function afterHref(projectId: string, orderIndex: number, assignmentId: string): string {
  const query = new URLSearchParams({ after: String(orderIndex + 1) });
  if (assignmentId) query.set("assignment", assignmentId);
  return `/projects/${projectId}/review?${query}`;
}

export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The ids and position a review form sends, or null when something is wrong. */
export function reviewTarget(formData: FormData): { questionId: string; projectId: string; orderIndex: number; assignmentId: string } | null {
  const questionId = String(formData.get("question_id") ?? "");
  const projectId = String(formData.get("project_id") ?? "");
  const assignmentId = String(formData.get("assignment_id") ?? "");
  const order = String(formData.get("order_index") ?? "");
  if (!UUID.test(questionId) || !UUID.test(projectId) || (assignmentId && !UUID.test(assignmentId)) || !/^\d{1,5}$/.test(order)) return null;
  return { questionId, projectId, orderIndex: Number(order), assignmentId };
}
