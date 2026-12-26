"use client";

import { startTransition, useActionState, useEffect, useRef, useState, type ChangeEvent, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { MAX_IMAGE_BYTES, MAX_IMAGE_LABEL } from "@/lib/upload-limits";
import { editQuestion, type EditState } from "./_actions/edit";
import { uploadQuestionImage, removeQuestionImage } from "./_actions/upload-image";

interface EditFormProps {
  questionId: string;
  projectId: string;
  updatedAt: string;
  questionText: string;
  choices: string[];
  imageUrl: string | null;
  /** The source has a picture for this question and nobody has decided about it. */
  pictureMissing: boolean;
}

const initialState: EditState = { error: null, savedAt: null };

export function EditForm({ questionId, projectId, updatedAt, questionText, choices, imageUrl, pictureMissing }: EditFormProps) {
  const router = useRouter();
  const [state, formAction, pending] = useActionState(editQuestion, initialState);
  const [open, setOpen] = useState(false);
  const [preview, setPreview] = useState<string | null>(null);
  const [imageBusy, setImageBusy] = useState<"uploading" | "removing" | null>(null);
  const [imageError, setImageError] = useState<string | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  const [closedFor, setClosedFor] = useState<number | null>(null);
  if (state.savedAt !== closedFor) {
    setClosedFor(state.savedAt);
    if (state.savedAt !== null) setOpen(false);
  }
  useEffect(() => {
    if (state.savedAt !== null) router.refresh();
  }, [state.savedAt, router]);

  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview); }, [preview]);

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    startTransition(() => formAction(data));
  }

  async function changeImage(kind: "uploading" | "removing", run: () => Promise<{ error: string | null }>) {
    setImageBusy(kind);
    setImageError(null);
    let error: string | null;
    try {
      error = (await run()).error;
    } catch {
      error = "The connection failed. The picture was not changed.";
    }
    // The saved picture comes back with the page; a failed one must not stay on screen.
    setPreview(null);
    if (fileRef.current) fileRef.current.value = "";
    setImageBusy(null);
    if (error) setImageError(error);
    else router.refresh();
  }

  function pickImage(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0];
    if (!file) return;
    if (file.size > MAX_IMAGE_BYTES) {
      setImageError(`The image must be under ${MAX_IMAGE_LABEL}.`);
      event.target.value = "";
      return;
    }
    setPreview(URL.createObjectURL(file));
    const data = new FormData();
    data.set("question_id", questionId);
    data.set("project_id", projectId);
    data.set("file", file);
    void changeImage("uploading", () => uploadQuestionImage({ error: null, image_path: null }, data));
  }

  const shown = preview ?? imageUrl;
  const fields = [...choices, ...Array(Math.max(0, 4 - choices.length)).fill("")] as string[];

  return (
    <div style={{ display: "grid", gap: 16, marginTop: 16 }}>
      {pictureMissing && (
        <div className="notice-amber">
          <p style={{ margin: "0 0 10px" }}>The source has a picture for this question, but none is attached. Add it below, or say it is not needed.</p>
          <button className="button button-sm" type="button" disabled={imageBusy !== null}
            onClick={() => void changeImage("removing", () => removeQuestionImage(questionId))}>
            This question needs no picture
          </button>
        </div>
      )}
      {!open && (
        <div className="btn-stack">
          <button className="button button--cancel" type="button" onClick={() => setOpen(true)}>Edit this question</button>
        </div>
      )}
      {imageError && !open && <p className="error" role="alert">{imageError}</p>}
      {open && (
        <>
          <div style={{ border: "1px solid var(--line)", borderRadius: 10, padding: 16 }}>
            <strong>Picture (optional)</strong>
            {shown && (
              <div style={{ marginTop: 10 }}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={shown} alt="Question picture" style={{ maxWidth: "100%", maxHeight: 300, borderRadius: 8, border: "1px solid var(--line)" }} />
              </div>
            )}
            <div className="flex-wrap" style={{ marginTop: 10, alignItems: "center" }}>
              <input type="file" aria-label="Choose a picture" accept="image/png,image/jpeg,image/webp,image/gif" ref={fileRef} onChange={pickImage} disabled={imageBusy !== null} />
              {imageUrl && (
                <button type="button" className="text-button text-button--danger" disabled={imageBusy !== null}
                  onClick={() => void changeImage("removing", () => removeQuestionImage(questionId))}>
                  Remove picture
                </button>
              )}
            </div>
            {imageBusy && <p className="project-meta" role="status">{imageBusy === "uploading" ? "Uploading…" : "Saving…"}</p>}
            {imageError && <p className="error" role="alert">{imageError}</p>}
          </div>

          <form className="form" onSubmit={submit} style={{ border: "1px solid var(--line)", borderRadius: 10, padding: 20, marginTop: 0 }}>
            <input type="hidden" name="question_id" value={questionId} />
            <input type="hidden" name="updated_at" value={updatedAt} />
            <label>
              Question
              <textarea name="question_text" rows={4} defaultValue={questionText} required />
            </label>
            {fields.map((choice, index) => (
              <label key={index}>
                Choice {String.fromCharCode(65 + index)}
                <input type="text" name="choice" defaultValue={choice} required />
              </label>
            ))}
            {state.error && <p className="error" role="alert">{state.error}</p>}
            <div className="btn-stack">
              <button className="button" type="submit" disabled={pending || imageBusy !== null}>{pending ? "Saving…" : "Save changes"}</button>
              <button className="button button--cancel" type="button" onClick={() => setOpen(false)}>Cancel</button>
            </div>
          </form>
        </>
      )}
    </div>
  );
}
