import Link from "next/link";
import { Pager, Search, Tabs, readQuery } from "@/components/list";
import { StatusTag } from "@/components/status";
import { money, today, when } from "@/lib/format";
import { METHOD, checkSummary, isWaiting, type Order } from "@/lib/payments";
import { call } from "@/lib/supabase";

export const metadata = { title: "Payments" };

const VIEWS: [string, string][] = [["waiting", "Waiting"], ["approved", "Approved"], ["refunded", "Refunded"], ["rejected", "Rejected"], ["unpaid", "Not paid"], ["all", "All"]];

export default async function Payments({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const query = readQuery(await searchParams, VIEWS.map((v) => v[0]));
  const { total, rows } = await call<{ total: number; rows: Order[] }>("admin_payments", { p_view: query.view, p_search: query.q || null, p_offset: query.from });
  const now = today();
  return (
    <>
      <h1>Payments</h1>
      <Search path="/payments" query={query} hint="Email, phone, sender, order or transfer number" />
      <section>
        <Tabs path="/payments" views={VIEWS} query={query} />
        {rows.length === 0 ? <p className="empty">{query.q ? `Nothing here matches “${query.q}”.` : query.view === "waiting" ? "No payment is waiting." : "None yet."}</p> : (
          <table className="list">
            <thead><tr><th>Student</th><th>Amount</th><th>How</th><th>{query.view === "waiting" ? "Reported" : "Date"}</th><th>{query.view === "waiting" ? "Automatic check" : "Status"}</th></tr></thead>
            <tbody>
              {rows.map((o) => (
                <tr key={o.id} className="link">
                  <td className="main"><Link className="cover" href={`/payments/${o.id}`}>{o.name ?? o.email ?? o.reference}</Link><span className="soft small num desk"><br />{o.reference}</span></td>
                  <td className="num end">{money(o.amount_minor)}</td>
                  <td className="desk">{o.method ? (METHOD[o.method] ?? o.method) : "–"}</td>
                  <td className="num sub">{o.method && <span className="phone">{METHOD[o.method] ?? o.method}, </span>}{when(o.decided_at ?? o.submitted_at ?? o.created_at)}</td>
                  <td className="line">{query.view === "waiting" ? checkSummary(o.check) : <StatusTag status={o.status} />}{query.view === "all" && isWaiting(o) && ` ${checkSummary(o.check)}`}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        <Pager path="/payments" query={query} total={total} page={25} />
      </section>
      <section>
        <h2>Save for your books</h2>
        <p>Every sale and refund between two days, as a spreadsheet.</p>
        <form action="/payments/export" className="form row">
          <label>From<input type="date" name="from" defaultValue={`${now.slice(0, 8)}01`} required /></label>
          <label>To<input type="date" name="to" defaultValue={now} required /></label>
          <button className="button plain fit">Download</button>
        </form>
      </section>
    </>
  );
}
