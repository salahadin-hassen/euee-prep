import { setFree, setHidden, uploadNotes } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { count, day, size } from "@/lib/format";
import { call } from "@/lib/supabase";

export const metadata = { title: "Content" };

interface Item { id: string; subject: string; version: string; size_bytes: number; published_at: string; hidden: string | null; downloads_30d: number; downloads: number }
interface Paper extends Item { title: string; stream: string; year: number; questions: number; free: boolean }
interface Notes extends Item { units: number }

export default async function Content() {
  const { papers, notes } = await call<{ papers: Paper[]; notes: Notes[] }>("admin_content");
  const years = [...new Set(papers.map((p) => p.year))];
  return (
    <>
      <section>
        <h1>Content</h1>
        <p>{count(papers.length, "paper")}, {papers.filter((p) => p.free).length} free. Hiding one takes it out of the app&apos;s list; phones that already have it keep it.</p>
      </section>
      {years.map((year) => (
        <section key={year}>
          <h2>{year} E.C.</h2>
          <table className="list even">
            <thead><tr><th>Paper</th><th>Questions</th><th>Downloads, 30 days</th><th>Published</th><th></th></tr></thead>
            <tbody>
              {papers.filter((p) => p.year === year).map((p) => (
                <tr key={p.id}>
                  <td className="main">{p.subject} <span className="soft">{p.stream === "natural_science" ? "Natural" : "Social"}</span> {p.free && <span className="tag good">Free</span>} {p.hidden && <span className="tag bad">Hidden</span>}</td>
                  <td className="num desk">{p.questions}</td>
                  <td className="num desk">{p.downloads_30d}</td>
                  <td className="num desk">{day(p.published_at)}, version {p.version}</td>
                  <td className="fold">
                    <details className="more"><summary aria-label={`Change ${p.subject} ${p.year}`}>Change</summary>
                      <p className="phone soft">{count(p.questions, "question")}, {count(p.downloads_30d, "download")} in 30 days. Version {p.version}, {day(p.published_at)}.</p>
                      <ActionForm action={setFree} button={p.free ? "Make it paid" : "Make it free"} tone="plain">
                        <input type="hidden" name="id" value={p.id} /><input type="hidden" name="free" value={p.free ? "no" : "yes"} />
                      </ActionForm>
                      <Hide item={p} />
                    </details>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>
      ))}
      <section>
        <h2>Notes</h2>
        {notes.length === 0 ? <p className="soft">No subject&apos;s full notes are published yet.</p> : (
          <table className="list even">
            <thead><tr><th>Subject</th><th>Units</th><th>Downloads, 30 days</th><th>Published</th><th></th></tr></thead>
            <tbody>
              {notes.map((n) => (
                <tr key={n.id}>
                  <td className="main" style={{ textTransform: "capitalize" }}>{n.subject.replaceAll("-", " ")} {n.hidden && <span className="tag bad">Hidden</span>}</td>
                  <td className="num desk">{n.units}</td><td className="num desk">{n.downloads_30d}</td>
                  <td className="num desk">{day(n.published_at)}, version {n.version}, {size(n.size_bytes)}</td>
                  <td className="fold"><details className="more"><summary aria-label={`Change ${n.subject} notes`}>Change</summary><p className="phone soft">{count(n.units, "unit")}, {count(n.downloads_30d, "download")} in 30 days. Version {n.version}, {day(n.published_at)}, {size(n.size_bytes)}.</p><Hide item={n} /></details></td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        <h3>Publish notes</h3>
        <ActionForm action={uploadNotes} button="Publish" busy="Publishing">
          <label>Notes file <span className="hint">The .zip built for one subject. Students with the unlock get it at once.</span><input type="file" name="file" accept=".zip,application/zip" required /></label>
        </ActionForm>
      </section>
    </>
  );
}

function Hide({ item }: { item: Item }) {
  return (
    <ActionForm action={setHidden} button={item.hidden ? "Show again" : "Hide"} tone={item.hidden ? "plain" : "danger"}>
      <input type="hidden" name="id" value={item.id} /><input type="hidden" name="hide" value={item.hidden ? "no" : "yes"} />
      {item.hidden ? <p className="soft">Hidden because: {item.hidden}</p> : <label>Reason to hide it<input name="reason" maxLength={300} required autoComplete="off" /></label>}
    </ActionForm>
  );
}
