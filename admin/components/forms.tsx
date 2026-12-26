"use client";

import { startTransition, useActionState, type FormEvent, type ReactNode } from "react";
import type { Result } from "@/app/actions";

/** A form whose button waits for the answer and shows it in place. */
export function ActionForm({ action, button, tone = "", busy = "Saving", className = "form", children }: {
  action: (previous: Result | null, form: FormData) => Promise<Result>;
  button: string;
  tone?: "" | "plain" | "danger";
  busy?: string;
  className?: string;
  children?: ReactNode;
}) {
  const [result, submit, pending] = useActionState(action, null);
  // Left to itself React empties the form after every answer, errors included.
  const keep = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    startTransition(() => submit(form));
  };
  return (
    <form action={submit} onSubmit={keep} className={className}>
      {children}
      <button className={`button fit ${tone}`} disabled={pending}>{pending ? `${busy}…` : button}</button>
      <p role="status" className={result?.ok ? "answer" : "answer no"} hidden={!result}>{result?.text}</p>
    </form>
  );
}
