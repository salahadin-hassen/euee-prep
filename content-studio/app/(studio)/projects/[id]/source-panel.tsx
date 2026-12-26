import { createClient } from "@/lib/supabase/server";
import { must } from "@/lib/supabase/must";
import { attachFigures, resolveChange } from "../../admin/content-source/actions";

/*
 * Where a paper imported from the content repository came from, and the
 * source changes waiting for a decision. Rendered only for such papers; a
 * manually uploaded paper shows nothing here.
 */

interface ImportRow {
  id: string;
  source_repository: string;
  paper_key: string;
  pack_id: string;
  question_file_path: string;
  baseline_commit_sha: string;
  rights_basis: string;
  provenance: { booklet_code?: string | null; origin_verified?: boolean; known_limits?: string | null; figures_withheld?: number[] } | null;
  created_at: string;
}

interface ChangeRow {
  id: string;
  source_key: string;
  kind: string;
  before: Record<string, unknown> | null;
  after: Record<string, unknown> | null;
  source_import_runs: { commit_sha: string } | null;
}

interface RunRow {
  commit_sha: string;
  result: string;
  change_count: number;
  created_at: string;
}

const LETTERS = ["A", "B", "C", "D"];

function text(v: unknown): string {
  if (v === null || v === undefined || v === "") return "(empty)";
  if (Array.isArray(v)) return v.map((c, i) => `${LETTERS[i] ?? i + 1}. ${String(c)}`).join("  ");
  return String(v);
}

function letter(v: unknown): string {
  return typeof v === "number" && LETTERS[v] ? LETTERS[v] : "none";
}

/** Studio value and source value, in words, for one change. */
function describe(c: ChangeRow): { now: string; source: string } {
  const b = c.before ?? {};
  const a = c.after ?? {};
  switch (c.kind) {
    case "added": return { now: "Not in the studio", source: text((a.question as Record<string, unknown> | undefined)?.prompt) };
    case "removed": return { now: text(b.question_text), source: "No longer in the source; accepting flags the question" };
    case "prompt_changed": return { now: text(b.question_text), source: text(a.prompt) };
    case "choices_changed": return { now: text(b.choices), source: text(a.choices) };
    case "answer_suggestion_changed": return { now: `Suggested ${letter(b.ai_predicted_choice_index)}`, source: `Suggested ${letter(a.correct_choice_index)}` };
    case "explanation_changed": return { now: text(b.explanation || b.explanation_draft), source: text(a.explanation) };
    case "figure_changed": return { now: b.image_path ? "Current figure" : "No figure", source: a.figure_sha256 ? `New figure (sha256 ${String(a.figure_sha256).slice(0, 12)})` : "No figure" };
    case "source_page_changed": return { now: `Page ${text(b.source_pdf_page)}`, source: `Page ${text(a.source_page)}` };
    case "reordered": return { now: `Position ${text(b.rank)}`, source: `Position ${text(a.rank)}` };
    default: return { now: "", source: "" };
  }
}

export async function SourcePanel({ projectId, isAdmin }: { projectId: string; isAdmin: boolean }) {
  const supabase = await createClient();
  const imp = must(await supabase
    .from("source_paper_imports")
    .select("id, source_repository, paper_key, pack_id, question_file_path, baseline_commit_sha, rights_basis, provenance, created_at")
    .eq("project_id", projectId)
    .maybeSingle());
  if (!imp) return null;
  const row = imp as ImportRow;

  let changes: ChangeRow[] = [];
  let runs: RunRow[] = [];
  type Eligibility = { eligible?: boolean; reason?: string };
  let eligibility: Eligibility | null = null;
  let missingFigures = 0;
  if (isAdmin) {
    const [c, r, e, q] = await Promise.all([
      supabase.from("source_question_changes")
        .select("id, source_key, kind, before, after, source_import_runs(commit_sha)")
        .eq("import_id", row.id).eq("status", "pending").order("source_key"),
      supabase.from("source_import_runs").select("commit_sha, result, change_count, created_at")
        .eq("import_id", row.id).order("created_at", { ascending: false }).limit(5),
      supabase.rpc("paper_distribution_eligibility", { p_project_id: projectId }),
      supabase.from("questions").select("id, source_hashes, image_path, source_figure_declined").eq("project_id", projectId).not("source_key", "is", null),
    ]);
    changes = (must(c) ?? []) as unknown as ChangeRow[];
    runs = (must(r) ?? []) as RunRow[];
    eligibility = (must(e) ?? null) as Eligibility | null;
    missingFigures = ((must(q) ?? []) as { source_hashes: { figure?: string | null } | null; image_path: string | null; source_figure_declined: boolean }[])
      .filter((x) => x.source_hashes?.figure && !x.image_path && !x.source_figure_declined).length;
  }

  return (
    <section className="panel" id="source">
      <div className="panel-head"><h2>Source</h2></div>
      <p className="project-meta" style={{ marginTop: 0 }}>
        Imported from {row.source_repository}, {row.paper_key} ({row.question_file_path}). Current source commit{" "}
        {row.baseline_commit_sha.slice(0, 12)}. Pack {row.pack_id}.
      </p>
      <p className="project-meta">
        Rights basis: {row.rights_basis}. Booklet {row.provenance?.booklet_code ?? "not recorded"}; origin{" "}
        {row.provenance?.origin_verified ? "verified" : "not verified"}.
        {row.provenance?.figures_withheld?.length ? ` Figures withheld in the source: Q${row.provenance.figures_withheld.join(", Q")}.` : ""}
        {row.provenance?.known_limits ? ` ${row.provenance.known_limits}` : ""}
      </p>
      {eligibility && (
        <p className={eligibility.eligible ? "success" : "error"}>
          {eligibility.eligible ? "Distribution allowed. " : "Distribution blocked. "}{eligibility.reason}
        </p>
      )}

      {isAdmin && missingFigures > 0 && (
        <form action={attachFigures} className="flex-wrap" style={{ alignItems: "center", marginBottom: 16 }}>
          <input type="hidden" name="project_id" value={projectId} />
          <span className="project-meta">{missingFigures} question(s) should have a figure from the source but none is attached.</span>
          <button className="button button-sm" type="submit">Attach missing figures</button>
        </form>
      )}

      {isAdmin && changes.length > 0 && (
        <>
          <h3>Source changes waiting for a decision ({changes.length})</h3>
          <p className="project-meta">
            Nothing here has changed the paper. Accepting a change applies the source value and sends the question
            back to review; rejecting keeps the studio copy. Reviewer edits are never overwritten without a decision here.
          </p>
          {changes.map((c) => {
            const d = describe(c);
            return (
              <div className="project-row" key={c.id} style={{ display: "block" }}>
                <div className="project-title">Q{c.source_key.split("#")[1]}: {c.kind.replace(/_/g, " ")}</div>
                <p className="project-meta" style={{ whiteSpace: "pre-wrap" }}>Studio now: {d.now}</p>
                <p className="project-meta" style={{ whiteSpace: "pre-wrap" }}>
                  Source at {c.source_import_runs?.commit_sha.slice(0, 12) ?? "the new commit"}: {d.source}
                </p>
                <form action={resolveChange} className="flex-wrap" style={{ alignItems: "center" }}>
                  <input type="hidden" name="project_id" value={projectId} />
                  <input type="hidden" name="change_id" value={c.id} />
                  <input name="note" placeholder="Note (optional)" maxLength={500} aria-label="Note" />
                  <button className="button button-sm" type="submit" name="decision" value="accept">Accept</button>
                  <button className="button button-sm button--cancel" type="submit" name="decision" value="reject">Reject</button>
                </form>
              </div>
            );
          })}
        </>
      )}

      {isAdmin && runs.length > 0 && (
        <>
          <h3>Imports</h3>
          {runs.map((r) => (
            <div className="project-meta" key={r.created_at + r.commit_sha}>
              {new Date(r.created_at).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short", timeZone: "Africa/Addis_Ababa" })}: commit{" "}
              {r.commit_sha.slice(0, 12)}, {r.result === "created" ? "first import" : r.result === "identical" ? "no changes" : `${r.change_count} change(s)`}
            </div>
          ))}
        </>
      )}
    </section>
  );
}
