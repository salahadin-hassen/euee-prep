import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { configuredContentSource } from "@/lib/content-source/config";
import { describeSourceError } from "@/lib/content-source/errors";
import { isCommitSha } from "@/lib/content-source/provider";
import type { SourcePaper } from "@/lib/content-source/paper";
import { loadPinnedPaper } from "@/lib/content-pipeline/import-service";
import { checkSourcePaper, type QualityIssue } from "@/lib/content-pipeline/quality";
import { buildImportPayload } from "@/lib/content-pipeline/import-payload";
import { distributionEligibility } from "@/lib/content-pipeline/rights";
import { importPaper } from "../actions";

export const dynamic = "force-dynamic";

/*
 * Step two: one paper at one commit. Shows what the import would do (a dry
 * run in the database, which writes nothing) before anything is imported.
 */

interface DryRun {
  result: string;
  project_id?: string;
  question_count?: number;
  change_count?: number;
  changes?: { source_key: string; kind: string }[];
}

const KIND_LABEL: Record<string, string> = {
  added: "New question",
  removed: "Question removed from the source",
  prompt_changed: "Question text changed",
  choices_changed: "Choices changed",
  answer_suggestion_changed: "Answer in the source changed",
  explanation_changed: "Explanation changed",
  figure_changed: "Figure changed",
  source_page_changed: "Source page changed",
  reordered: "Moved to a different position",
};

export default async function SourcePaperPage({
  searchParams,
}: {
  searchParams: Promise<{ commit?: string; key?: string; ok?: string; error?: string }>;
}) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  const params = await searchParams;
  const commit = params.commit ?? "";
  const key = params.key ?? "";
  if (!isCommitSha(commit)) redirect("/admin/content-source");

  let paper: SourcePaper;
  try {
    const source = configuredContentSource();
    paper = await loadPinnedPaper(source.provider, source.repository, commit, key);
  } catch (error) {
    return (
      <main className="content">
        <Link className="back-link" href="/admin/content-source">Content repository</Link>
        <h1>{key}</h1>
        <p className="error" role="alert">{describeSourceError(error)}</p>
      </main>
    );
  }

  const report = checkSourcePaper(paper);
  const rights = distributionEligibility(paper.provenance?.rights_basis);
  let dryRun: DryRun | null = null;
  let dryRunError: string | null = null;
  if (report.errors.length === 0) {
    const { data, error } = await supabase.rpc("import_source_paper", { p_payload: buildImportPayload(paper), p_dry_run: true });
    if (error) dryRunError = error.message;
    else dryRun = data as DryRun;
  }
  const canImport = dryRun !== null && ["would_create", "changes", "identical"].includes(dryRun.result);
  const actionLabel = dryRun?.result === "would_create"
    ? "Import as a draft paper"
    : dryRun?.result === "changes" ? `Record ${dryRun.change_count} change(s) for review` : "Record this commit";

  return (
    <main className="content">
      <div className="paper-header">
        <Link className="back-link" href={`/admin/content-source?ref=${commit}`}>Content repository</Link>
        <h1>{paper.catalog.title}</h1>
        <div className="paper-meta">
          {paper.key}; pack {paper.catalog.pack_id}; commit {commit.slice(0, 12)}
        </div>
      </div>
      {params.ok && <p className="success" role="status">{params.ok}</p>}
      {params.error && <p className="error" role="alert">{params.error}</p>}

      <section className="panel">
        <div className="panel-head"><h2>What importing does</h2></div>
        {report.errors.length > 0 && <p className="error">This paper has {report.errors.length} error(s), so it cannot be imported. Fix them in the content repository and pick the new commit.</p>}
        {dryRunError && <p className="error">{dryRunError}</p>}
        {dryRun?.result === "would_create" && <p>Creates a new draft paper with {dryRun.question_count} questions, all unverified. The answers and explanations from the source are kept as suggestions and drafts for reviewers.</p>}
        {dryRun?.result === "identical" && <p>The paper is already in the studio with the same content. Importing only records this commit as the new source baseline.</p>}
        {dryRun?.result === "already_imported" && <p>This commit was already imported for this paper.</p>}
        {dryRun?.result === "blocked_pending" && <p className="error">This paper has source changes waiting for review. Resolve them on the studio paper before importing another commit.</p>}
        {dryRun?.result === "changes" && (
          <>
            <p>The paper is already in the studio. Importing records these changes for review; none of them is applied until an admin accepts it.</p>
            <ul>
              {(dryRun.changes ?? []).map((c) => (
                <li key={`${c.kind}-${c.source_key}`}>Q{c.source_key.split("#")[1]}: {KIND_LABEL[c.kind] ?? c.kind}</li>
              ))}
            </ul>
          </>
        )}
        {dryRun?.project_id && <p><Link className="back-link" href={`/projects/${dryRun.project_id}#source`}>Open the studio paper</Link></p>}
        {canImport && (
          <form action={importPaper}>
            <input type="hidden" name="commit" value={commit} />
            <input type="hidden" name="key" value={paper.key} />
            <button className="button" type="submit">{actionLabel}</button>
          </form>
        )}
        <p className="project-meta">
          Distribution: {rights.eligible ? "allowed" : "blocked"}. {rights.reason} Importing does not change this.
        </p>
      </section>

      <section className="panel">
        <div className="panel-head"><h2>Provenance</h2></div>
        {paper.provenance ? (
          <dl className="project-meta" style={{ margin: 0 }}>
            <dt>Rights basis</dt><dd>{paper.provenance.rights_basis}</dd>
            <dt>Booklet</dt><dd>{paper.provenance.booklet_code ?? "not recorded"}</dd>
            <dt>Reported origin</dt><dd>{paper.provenance.reported_origin ?? "not recorded"} ({paper.provenance.origin_verified ? "verified" : "not verified"})</dd>
            <dt>Source scans (not in the repository)</dt>
            <dd>{paper.provenance.source_scans.map((s) => `${s.file} (sha256 ${s.sha256.slice(0, 12)})`).join("; ") || "none recorded"}</dd>
            {paper.provenance.known_limits && (<><dt>Known limits</dt><dd>{paper.provenance.known_limits}</dd></>)}
            <dt>Question file</dt><dd>{paper.questionFile.path} (sha256 {paper.questionFile.sha256.slice(0, 12)})</dd>
          </dl>
        ) : <p className="error">No provenance record for this paper.</p>}
      </section>

      <Issues title={`Errors (${report.errors.length})`} issues={report.errors} />
      <Issues title={`Warnings (${report.warnings.length})`} issues={report.warnings} note="Warnings do not block an import. Automated checks cannot establish that a question or answer is correct; reviewers do that." />

      <section className="panel">
        <div className="panel-head"><h2>Questions ({paper.questions.length})</h2></div>
        {paper.questions.map((q) => (
          <article key={q.sourceKey} className="project-row" style={{ display: "block" }}>
            <div className="project-title">Q{q.number}{q.sourcePage !== null ? `, page ${q.sourcePage}` : ""}</div>
            <p style={{ whiteSpace: "pre-wrap" }}>{q.prompt}</p>
            {q.figure && (
              // eslint-disable-next-line @next/next/no-img-element -- a verified figure from the pinned commit, inlined
              <img
                alt={`Figure for question ${q.number}`}
                src={`data:image/png;base64,${Buffer.from(q.figure.bytes).toString("base64")}`}
                style={{ maxWidth: 420, height: "auto", display: "block", marginBottom: 8 }}
              />
            )}
            <ol type="A" style={{ margin: 0 }}>
              {q.choices.map((c, i) => (
                <li key={i}>{c}{q.correctChoiceIndex === i ? " (answer in the source; a suggestion until reviewed)" : ""}</li>
              ))}
            </ol>
            {q.correctChoiceIndex === null && <p className="project-meta">No answer in the source.</p>}
            {q.explanation && <p className="project-meta" style={{ whiteSpace: "pre-wrap" }}>Draft explanation: {q.explanation}</p>}
          </article>
        ))}
      </section>
    </main>
  );
}

function Issues({ title, issues, note }: { title: string; issues: QualityIssue[]; note?: string }) {
  if (issues.length === 0) return null;
  return (
    <section className="panel">
      <div className="panel-head"><h2>{title}</h2></div>
      {note && <p className="project-meta" style={{ marginTop: 0 }}>{note}</p>}
      <ul>
        {issues.map((i, n) => (
          <li key={n}>{i.sourceKey ? `Q${i.sourceKey.split("#")[1]}: ` : ""}{i.message} <span className="badge">{i.code}</span></li>
        ))}
      </ul>
    </section>
  );
}
