"use client";

import { startTransition, useActionState, type FormEvent } from "react";
import { flagQuestion, type FlagState } from "./_actions/flag";
import { TargetFields, type ReviewTargetProps } from "./target-fields";

const initialState: FlagState = { error: null };

export function FlagForm({ target, note }: { target: ReviewTargetProps; note: string | null }) {
  const [state, formAction, pending] = useActionState(flagQuestion, initialState);

  // Submitted by hand: React clears the form after a form action, and a failed
  // save must keep what was typed.
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    startTransition(() => formAction(data));
  }

  return (
    <form className="form" onSubmit={submit} style={{ border: "1px solid var(--line)", borderRadius: 10, padding: 16, marginTop: 12 }}>
      <TargetFields {...target} />
      <label>
        What looks wrong? (optional)
        <input type="text" name="flag_note" maxLength={2000} defaultValue={note ?? ""} placeholder="For example: unclear wording, picture missing" />
      </label>
      {state.error && <p className="error" role="alert">{state.error}</p>}
      <button className="button button--amber" type="submit" disabled={pending}>
        {pending ? "Flagging…" : "Flag & skip"}
      </button>
    </form>
  );
}
