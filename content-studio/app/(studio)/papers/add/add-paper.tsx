"use client";

import Link from "next/link";
import { useState, type DragEvent } from "react";
import { Questions, splitPassage } from "@/components/questions";
import type { ChangedPart, PackQuestion, QuestionChange } from "@/lib/paper-changes";
import type { PaperIdentity, PaperIssue } from "@/lib/paper-files";
import type { PaperCheck } from "@/lib/publish-pack";
import { MAX_UPLOAD_BYTES } from "@/lib/upload-limits";
import { wordDiff, type DiffPart } from "@/lib/word-diff";
import { checkFiles, publishFiles } from "../actions";

const nameOf = (p: PaperIdentity) =>
  `${p.subject} ${p.year}${p.round > 1 ? `, round ${p.round}` : ""}, ${p.stream === "natural_science" ? "natural" : "social"} science`;
const count = (n: number, one: string, many = `${one}s`) => `${n} ${n === 1 ? one : many}`;
const LOST = "The Studio could not be reached. Check your connection and try again.";

/** A dropped folder arrives as one entry; its files are read out, one level deep. */
async function dropped(event: DragEvent): Promise<File[]> {
  const entries = [...event.dataTransfer.items].map((i) => i.webkitGetAsEntry?.()).filter((e) => e != null);
  if (!entries.some((e) => e.isDirectory)) return [...event.dataTransfer.files];
  const file = (e: FileSystemEntry) => new Promise<File>((ok, no) => (e as FileSystemFileEntry).file(ok, no));
  const inside = async (e: FileSystemEntry): Promise<File[]> => {
    if (e.isFile) return [await file(e)];
    const reader = (e as FileSystemDirectoryEntry).createReader();
    const all: FileSystemEntry[] = [];
    // A reader hands out at most 100 entries at a time.
    for (;;) {
      const some = await new Promise<FileSystemEntry[]>((ok, no) => reader.readEntries(ok, no));
      if (some.length === 0) break;
      all.push(...some);
    }
    return Promise.all(all.filter((x) => x.isFile).map(file));
  };
  return (await Promise.all(entries.map(inside))).flat();
}

export function AddPaper() {
  const [files, setFiles] = useState<File[]>([]);
  const [check, setCheck] = useState<PaperCheck | null>(null);
  const [busy, setBusy] = useState<"checking" | "publishing" | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState<{ packId: string; version: string } | null>(null);
  const [over, setOver] = useState(false);

  async function take(chosen: File[]) {
    if (busy || chosen.length === 0) return;
    // The folder also holds build scripts, and sometimes the exam scan. Those never leave this computer.
    const mine = chosen.filter((f) => /\.(json|png)$/i.test(f.name));
    setCheck(null);
    setDone(null);
    setFiles(mine);
    if (mine.length === 0) return setError("There is no paper here. A paper is one .json file and its .png pictures.");
    if (mine.reduce((n, f) => n + f.size, 0) > MAX_UPLOAD_BYTES) return setError("These files are too large for one paper.");
    setError(null);
    setBusy("checking");
    try {
      const form = new FormData();
      mine.forEach((f) => form.append("file", f));
      const answer = await checkFiles(form);
      setCheck(answer.check);
      setError(answer.error);
    } catch {
      setError(LOST);
    }
    setBusy(null);
  }

  async function publish() {
    if (!check?.fingerprint) return;
    setBusy("publishing");
    setError(null);
    try {
      const form = new FormData();
      files.forEach((f) => form.append("file", f));
      form.set("fingerprint", check.fingerprint);
      form.set("live", check.live ?? "");
      const answer = await publishFiles(form);
      setDone(answer.published);
      setError(answer.error);
    } catch {
      setError("The Studio did not answer, so this may or may not have been published. Check the same files again to see.");
      setCheck(null);
    }
    setBusy(null);
  }

  const pictures = files.filter((f) => /\.png$/i.test(f.name)).length;
  const paper = files.find((f) => /\.json$/i.test(f.name));

  return (
    <>
      <label
        className={`drop${files.length ? " small" : ""}${over ? " over" : ""}`}
        onDragOver={(e) => { e.preventDefault(); setOver(true); }}
        onDragLeave={() => setOver(false)}
        onDrop={async (e) => { e.preventDefault(); setOver(false); try { await take(await dropped(e)); } catch { setError("Those files could not be read. Choose them instead."); } }}
      >
        <strong>{files.length ? `${paper?.name ?? "No .json file"}${pictures ? ` and ${count(pictures, "picture")}` : ""}` : <><span className="desk">Drop the paper here</span><span className="phone">Choose the paper&apos;s files</span></>}</strong>
        <span className="soft">{files.length ? <><span className="desk">Drop or choose other files</span><span className="phone">Choose other files</span></> : <><span className="desk">or choose its files, such as</span><span className="phone">Such as</span> physics-2016.json and q07.png</>}</span>
        <input type="file" multiple accept=".json,.png" disabled={busy !== null} onChange={(e) => { const chosen = [...(e.target.files ?? [])]; e.target.value = ""; void take(chosen); }} />
      </label>

      <div role="status">
        {busy === "checking" && <p className="note">Checking the paper…</p>}
        {error && <p className="note bad">{error}</p>}
        {done && <p className="note good">Published. Students get version {done.version} the next time the app looks for papers. <Link href={`/papers/${done.packId}`}>Open the paper</Link></p>}
      </div>

      {check && !done && <Result check={check} busy={busy !== null} publishing={busy === "publishing"} onPublish={publish} />}
    </>
  );
}

function Result({ check, busy, publishing, onPublish }: { check: PaperCheck; busy: boolean; publishing: boolean; onPublish: () => void }) {
  const { problems, hints, live, next, changes } = check;
  const added = changes?.changed.filter((c) => !c.before).length ?? 0;
  const corrected = (changes?.changed.length ?? 0) - added;
  const verdict = problems.length > 0
    ? `Nothing can be published until ${problems.length === 1 ? "this is" : "these are"} fixed in the paper's files.`
    : !live
      ? `A new paper with ${count(check.count, "question")}. Read it through, then publish it.`
      : !next
        ? `Students already have exactly this paper (version ${live}). There is nothing to publish.`
        : changes && changes.changed.length > 0
          ? `${[corrected > 0 && `${count(corrected, "question")} ${corrected === 1 ? "changes" : "change"}`, added > 0 && `${count(added, "question")} ${added === 1 ? "is" : "are"} added`].filter(Boolean).join(" and ")}. The other ${changes.same} stay as they are.`
          : `The questions are the same; only the paper's details differ from version ${live}.`;
  return (
    <>
      <section>
        <h2>{nameOf(check.identity)}</h2>
        <p>{verdict}</p>
        {problems.length > 0 && <Issues items={problems} />}
        {hints.length > 0 && (
          <details className="more">
            <summary>{count(hints.length, "thing")} worth a look, none of which stops you</summary>
            <Issues items={hints} />
          </details>
        )}
      </section>
      {problems.length === 0 && changes && changes.changed.length > 0 && (
        <section>{changes.changed.map((c) => <Change key={c.number} change={c} />)}</section>
      )}
      {check.questions.length > 0 && <Questions questions={check.questions} />}
      {next && problems.length === 0 && (
        <div className="go">
          <button className="button" onClick={onPublish} disabled={busy}>{publishing ? "Publishing…" : live ? `Publish version ${next}` : "Publish this paper"}</button>
          <span className="soft">{live ? "Students keep their answers and get the correction as an update." : "It appears in the app's list at once."}</span>
        </div>
      )}
    </>
  );
}

function Issues({ items }: { items: PaperIssue[] }) {
  return (
    <ul className="issues">
      {items.map((i, n) => (
        <li key={n}><b>{i.question === null ? "The whole paper" : `Question ${i.question}${i.booklet ? ` (booklet ${i.booklet})` : ""}`}</b><span>{i.text}</span></li>
      ))}
    </ul>
  );
}

const TEXT: Partial<Record<ChangedPart, (q: PackQuestion) => string>> = {
  question: (q) => q.prompt,
  choices: (q) => q.choices.map((c, i) => `${"ABCDEFGH"[i]}  ${c}`).join("\n"),
  answer: (q) => `${"ABCDEFGH"[q.correct_choice_index]}  ${q.choices[q.correct_choice_index]}`,
  explanation: (q) => q.explanation || "None",
  page: (q) => (q.source_page ? `Page ${q.source_page}` : "None"),
};
const PART_NAMES: Record<ChangedPart, string> = { question: "Question", choices: "Choices", answer: "Answer", explanation: "Explanation", picture: "Picture", page: "Booklet page" };

function Change({ change: { number, before, after, parts } }: { change: QuestionChange }) {
  if (!before) {
    return (
      <article className="change">
        <h3>Question {number} <span className="tag">New</span></h3>
        <Questions questions={[after]} />
      </article>
    );
  }
  return (
    <article className="change">
      <h3>Question {number} {parts.map((p) => <span className="tag" key={p}>{PART_NAMES[p]}</span>)}</h3>
      {!parts.includes("question") && <p className="soft">{splitPassage(after.prompt)[1]}</p>}
      {parts.map((part) => {
        const text = TEXT[part];
        // Two answers often share words; the answer is one thing, so it changes whole.
        const diff: DiffPart[] = !text ? [] : part === "answer" ? [{ text: text(before), kind: "out" }, { text: text(after), kind: "in" }] : wordDiff(text(before), text(after));
        const side = (which: "out" | "in", q: PackQuestion) => text
          ? diff.filter((d) => d.kind === "same" || d.kind === which).map((d, i) => d.kind === "same" ? d.text : which === "out" ? <del key={i}>{d.text}</del> : <ins key={i}>{d.text}</ins>)
          // eslint-disable-next-line @next/next/no-img-element
          : q.image ? <img src={q.image} alt={`Picture for question ${number}`} /> : "No picture";
        return (
          <div className="pair" key={part}>
            <div><span className="which">{PART_NAMES[part]} students have</span>{side("out", before)}</div>
            <div><span className="which">After publishing</span>{side("in", after)}</div>
          </div>
        );
      })}
    </article>
  );
}
