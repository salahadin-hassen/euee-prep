export interface ReviewTargetProps {
  questionId: string;
  projectId: string;
  orderIndex: number;
  assignmentId: string | null;
}

/** Which question a review form is about, and where to go next. */
export function TargetFields({ questionId, projectId, orderIndex, assignmentId }: ReviewTargetProps) {
  return (
    <>
      <input type="hidden" name="question_id" value={questionId} />
      <input type="hidden" name="project_id" value={projectId} />
      <input type="hidden" name="order_index" value={orderIndex} />
      <input type="hidden" name="assignment_id" value={assignmentId ?? ""} />
    </>
  );
}
