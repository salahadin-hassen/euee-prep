"use client";

import { startTransition, useActionState, type FormEvent } from "react";
import { reopenQuestion, reviewQuestion, type ReviewState } from "./_actions/review";
import { TargetFields, type ReviewTargetProps } from "./target-fields";

const initialState: ReviewState = { error: null };

export function ReviewForm({ target, choices, explanation }: { target: ReviewTargetProps; choices: string[]; explanation: string }) {
  const [state, formAction, pending] = useActionState(reviewQuestion, initialState);

  // Submitted by hand so an error leaves the answer and the text in place.
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    startTransition(() => formAction(data));
  }

  return (
    <form onSubmit={submit} className="form" style={{ marginTop: 16 }}>
      <TargetFields {...target} />
      {/* Edited choices clear the selection: it was made for the old ones. */}
      <fieldset key={JSON.stringify(choices)}>
        <legend>Correct answer</legend>
        <div className="choice-row">
          {choices.map((choice, index) => (
            <label key={index}>
              <input type="radio" name="correct_answer" value={choice} required />
              {String.fromCharCode(65 + index)}
            </label>
          ))}
        </div>
      </fieldset>
      <label>
        Explanation
        <textarea name="explanation" rows={5} defaultValue={explanation} placeholder="Why this answer is right. Students read exactly this text." />
      </label>
      <p className="project-meta" style={{ margin: 0 }}>
        Saving means you have read the explanation too. Leave it empty to show students no explanation.
      </p>
      {state.error && <p className="error" role="alert">{state.error}</p>}
      <button className="button" type="submit" disabled={pending}>{pending ? "Saving…" : "Save & next"}</button>
    </form>
  );
}

export function ReopenForm({ target }: { target: ReviewTargetProps }) {
  const [state, formAction, pending] = useActionState(reopenQuestion, initialState);
  return (
    <form action={formAction} className="form" style={{ marginTop: 16 }}>
      <TargetFields {...target} />
      <p className="project-meta" style={{ margin: 0 }}>
        Reopening sends this question and its paper back to review. Students keep the published copy until you publish again.
      </p>
      {state.error && <p className="error" role="alert">{state.error}</p>}
      <button className="button" type="submit" disabled={pending}>{pending ? "Reopening…" : "Reopen question"}</button>
    </form>
  );
}
