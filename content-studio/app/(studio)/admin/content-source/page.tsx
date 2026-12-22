import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { configuredContentSource, contentSourceStatus } from "@/lib/content-source/config";
import { describeSourceError } from "@/lib/content-source/errors";
import { loadSnapshot, type SourceSnapshot } from "@/lib/content-source/snapshot";

export const dynamic = "force-dynamic";

/*
 * Step one of a source import: pick a commit of the private content
 * repository and see what it holds. Everything here is read-only; importing
 * happens from a paper's own page.
 */

interface ImportRow {
  project_id: string;
  paper_key: string;
  baseline_commit_sha: string;
}

const short = (sha: string) => sha.slice(0, 12);

export default async function ContentSourcePage({
  searchParams,
}: {
  searchParams: Promise<{ ref?: string; error?: string }>;
}) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  const params = await searchParams;
  const status = contentSourceStatus();
  const ref = params.ref?.trim() || "main";

  return (
    <main className="content">
      <h1>Content repository</h1>
      <p className="lede">
        Import papers from the private content repository at a fixed commit. An import creates a draft for review;
        it never publishes anything and never changes a paper that has already been reviewed.
      </p>
      {params.error && <p className="error" role="alert">{params.error}</p>}

      <section className="panel">
        <div className="panel-head"><h2>Source</h2></div>
        {status.mode === "disabled" ? (
          <p className="project-meta" style={{ margin: 0 }}>
            No content source is configured for this deployment, so nothing contacts the repository. Manual JSON
            upload on each paper keeps working. See docs/content-pipeline.md to connect one.
          </p>
        ) : (
          <>
            <p className="project-meta" style={{ marginTop: 0 }}>
              {status.repository} through {status.mode === "local" ? "a local clone (development only)" : status.credential === "github_app" ? "the GitHub App (read-only)" : status.credential === "token" ? "a read-only token" : "GitHub, with no credential set"}
            </p>
            <form className="flex-wrap" method="get" style={{ alignItems: "center" }}>
              <label htmlFor="ref">Branch, tag or commit</label>
              <input id="ref" name="ref" defaultValue={ref} maxLength={100} style={{ minWidth: 280 }} />
              <button className="button button-sm" type="submit">Show papers</button>
            </form>
          </>
        )}
      </section>

      {status.mode !== "disabled" && <Papers gitRef={ref} />}
    </main>
  );
}

async function Papers({ gitRef }: { gitRef: string }) {
  let snapshot: SourceSnapshot;
  try {
    const source = configuredContentSource();
    snapshot = await loadSnapshot(source.provider, source.repository, gitRef);
  } catch (error) {
    return <p className="error" role="alert">{describeSourceError(error)}</p>;
  }

  const supabase = await createClient();
  const { data } = await supabase
    .from("source_paper_imports")
    .select("project_id, paper_key, baseline_commit_sha")
    .eq("source_repository", snapshot.repository);
  const imported = new Map(((data ?? []) as ImportRow[]).map((r) => [r.paper_key, r]));

  return (
    <section className="panel">
      <div className="panel-head">
        <h2>{snapshot.papers.length} papers at {short(snapshot.commitSha)}</h2>
      </div>
      <p className="project-meta" style={{ marginTop: 0 }}>
        Commit {snapshot.commitSha}. The manifest was checked; each file is checked against it when a paper is opened.
      </p>
      {snapshot.papers.map((p) => {
        const prov = snapshot.provenance.get(p.paper_key);
        const imp = imported.get(p.paper_key);
        const notes = [
          `${p.question_count} questions`,
          prov ? `rights: ${prov.rights_basis}` : "no provenance record",
          p.figures_withheld.length ? `${p.figures_withheld.length} figure(s) withheld` : null,
          p.pack_id_collision ? `pack ID shared with ${p.pack_id_collision}` : null,
          p.published ? `live as ${p.published.pack_version}` : "not live",
          imp ? (imp.baseline_commit_sha === snapshot.commitSha ? "imported at this commit" : `imported at ${short(imp.baseline_commit_sha)}`) : null,
        ].filter(Boolean);
        return (
          <div className="project-row" key={p.paper_key}>
            <div>
              <div className="project-title">{p.title}</div>
              <div className="project-meta">{p.paper_key}; {notes.join("; ")}</div>
            </div>
            <div className="flex-wrap">
              {imp && <Link className="back-link" href={`/projects/${imp.project_id}#source`}>Studio paper</Link>}
              <Link className="button button-sm" href={`/admin/content-source/paper?commit=${snapshot.commitSha}&key=${encodeURIComponent(p.paper_key)}`}>
                Inspect
              </Link>
            </div>
          </div>
        );
      })}
    </section>
  );
}
