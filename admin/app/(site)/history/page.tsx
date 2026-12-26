import { Pager, Search, readQuery } from "@/components/list";
import { when } from "@/lib/format";
import { historyText, type LogEntry } from "@/lib/history";
import { call } from "@/lib/supabase";

export const metadata = { title: "History" };

const who = (l: LogEntry) => l.actor ?? (l.action.startsWith("payment_check") ? "Automatic check" : "The server");

export default async function History({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const query = readQuery(await searchParams, [""]);
  const { total, rows } = await call<{ total: number; rows: LogEntry[] }>("admin_history", { p_search: query.q || null, p_offset: query.from });
  return (
    <>
      <section>
        <h1>History</h1>
        <p className="soft">Every payment decision and every change to prices, accounts, access and content. Nobody can edit or delete it, administrators included.</p>
      </section>
      <Search path="/history" query={query} hint="Order number, paper or email" />
      <section>
        {rows.length === 0 ? <p className="empty">Nothing found.</p> : (
          <table className="list">
            <thead><tr><th>When</th><th>What</th><th>About</th><th>Who</th></tr></thead>
            <tbody>
              {rows.map((l) => (
                <tr key={l.id}><td className="num sub">{when(l.at)}<span className="phone">, {who(l)}</span></td><td className="main">{historyText(l)}</td><td className="soft line">{l.entity_key}</td><td className="desk">{who(l)}</td></tr>
              ))}
            </tbody>
          </table>
        )}
        <Pager path="/history" query={query} total={total} page={50} />
      </section>
    </>
  );
}
