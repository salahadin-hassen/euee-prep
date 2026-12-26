"use client";

import { useActionState } from "react";
import { ALL_SUBJECTS } from "@/lib/subjects";
import { MAX_EXAM_YEAR, MIN_EXAM_YEAR } from "@/lib/published-papers";
import { createProject, type CreateProjectState } from "../../_actions/project";

const initialState: CreateProjectState = { error: null };

export function NewProjectForm() {
  const [state, formAction, pending] = useActionState(createProject, initialState);
  return (
    <form className="form" action={formAction}>
      <label>Project title<input type="text" name="title" required placeholder="e.g. 2016 E.C. Mathematics" /></label>
      <label>Subject<select name="subject" required defaultValue=""><option value="" disabled>Select subject</option>{ALL_SUBJECTS.map((subject) => <option key={subject}>{subject}</option>)}</select></label>
      <label>Exam year<input type="number" name="exam_year" required min={MIN_EXAM_YEAR} max={MAX_EXAM_YEAR} placeholder="e.g. 2016" /></label>
      <label>Stream<select name="stream" required defaultValue=""><option value="" disabled>Select stream</option><option value="natural_science">Natural Science</option><option value="social_science">Social Science</option></select></label>
      {state.error && <p className="error" role="alert">{state.error}</p>}
      <button className="button" type="submit" disabled={pending}>{pending ? "Creating..." : "Create project"}</button>
    </form>
  );
}
