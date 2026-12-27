import Link from "next/link";
import { Pager, Search, Tabs, readQuery } from "@/components/list";
import { ago, day } from "@/lib/format";
import { call } from "@/lib/supabase";

export const metadata = { title: "Students" };

const VIEWS: [string, string][] = [["all", "All"], ["paid", "Paid"], ["given", "Free access"], ["none", "No access"]];
interface Row { user_id: string; name: string | null; email: string | null; phone: string; created_at: string; last_sign_in_at: string | null; access: "paid" | "given" | "none" }

export default async function Students({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const query = readQuery(await searchParams, VIEWS.map((v) => v[0]));
  const { total, rows } = await call<{ total: number; rows: Row[] }>("admin_students", { p_view: query.view, p_search: query.q || null, p_offset: query.from });
  return (
    <>
      <section>
        <h1>Students</h1>
        <p className="soft">Everyone who made an account. It can be skipped, so many students who use only the free papers are not here.</p>
      </section>
      <Search path="/students" query={query} hint="Name or phone" />
      <section>
        <Tabs path="/students" views={VIEWS} query={query} />
        {rows.length === 0 ? <p className="empty">{query.q ? `Nobody here matches “${query.q}”.` : "Nobody yet."}</p> : (
          <table className="list">
            <thead><tr><th>Name</th><th>Phone</th><th>Joined</th><th>Last signed in</th><th>Access</th></tr></thead>
            <tbody>
              {rows.map((s) => (
                <tr key={s.user_id} className="link">
                  <td className="main"><Link className="cover" href={`/students/${s.user_id}`}>{s.name ?? s.email ?? "Student"}</Link></td>
                  <td className="num sub">{s.phone}<span className="phone">, joined {day(s.created_at)}</span></td>
                  <td className="num desk">{day(s.created_at)}</td>
                  <td className="desk">{ago(s.last_sign_in_at)}</td>
                  <td className="end">{s.access === "none" ? <span className="tag">None</span> : <span className="tag good">{s.access === "paid" ? "Paid" : "Given free"}</span>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        <Pager path="/students" query={query} total={total} page={25} />
      </section>
    </>
  );
}
