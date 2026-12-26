import Link from "next/link";
import { must } from "@/lib/supabase/must";
import { createClient } from "@/lib/supabase/server";
import { arrangeShelf, roundOf, STREAM_NAMES, type ShelfPaper } from "@/lib/shelf";

export const metadata = { title: "Papers" };

export default async function Papers() {
  const supabase = await createClient();
  const rows = must(await supabase.from("published_papers").select("pack_id, pack_version, subject_title, subject_slug, stream, year, question_count"));
  const shelf = arrangeShelf((rows ?? []) as ShelfPaper[]);
  return (
    <>
      <section className="head">
        <div>
          <h1>Papers</h1>
          <p>{shelf.papers} in the app, {shelf.questions.toLocaleString("en")} questions. Open one to read it with its answers.</p>
        </div>
        <Link className="button" href="/papers/add">Add or correct a paper</Link>
      </section>
      {shelf.papers === 0 ? <p className="empty">The app has no papers yet. Add the first one.</p> : shelf.streams.map(({ stream, rows }) => (
        <section key={stream}>
          <h2>{STREAM_NAMES[stream] ?? stream}</h2>
          <table className="shelf">
            <thead><tr><th scope="col">Questions in each paper</th>{shelf.years.map((y) => <th scope="col" key={y}>{y}</th>)}</tr></thead>
            <tbody>
              {rows.map((row) => (
                <tr key={row.subject}>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <th scope="row"><div><img src={`/subjects/${row.slug}.webp`} alt="" width={36} height={36} />{row.subject}</div></th>
                  {shelf.years.map((year) => {
                    const papers = row.years.get(year) ?? [];
                    return (
                      <td key={year}>
                        {papers.length === 0 ? <div className="gap"><span className="hide">No {year} paper</span></div> : (
                          <div className="cell">
                            {papers.map((p) => (
                              <Link key={p.pack_id} className="spine" href={`/papers/${p.pack_id}`} aria-label={`${row.subject} ${year}${roundOf(p.pack_id) > 1 ? ` round ${roundOf(p.pack_id)}` : ""}, ${p.question_count} questions, version ${p.pack_version}`}>
                                <span className="year">{year}</span>{p.question_count}
                                {roundOf(p.pack_id) > 1 && <small>round {roundOf(p.pack_id)}</small>}
                              </Link>
                            ))}
                          </div>
                        )}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </section>
      ))}
    </>
  );
}
