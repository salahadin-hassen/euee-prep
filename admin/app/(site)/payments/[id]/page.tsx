import Link from "next/link";
import { notFound } from "next/navigation";
import { approve, refund, reject } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { StatusTag } from "@/components/status";
import { money, when } from "@/lib/format";
import { historyText, type LogEntry } from "@/lib/history";
import { STATUS, checkSummary, compare, isWaiting, needsBankNumber, type Order, type OrderStatus } from "@/lib/payments";
import type { Settings } from "@/lib/settings";
import { call } from "@/lib/supabase";

export const metadata = { title: "Payment" };

interface Detail extends Order {
  other_orders: { id: string; reference: string; status: OrderStatus; created_at: string }[];
  same_transfer: { id: string; reference: string; status: OrderStatus; same_student: boolean }[];
  history: LogEntry[];
}

export default async function Payment({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/.test(id)) notFound();
  const [o, settings] = await Promise.all([call<Detail | null>("admin_payment", { p_order_id: id }), call<Settings>("admin_settings")]);
  if (!o) notFound();
  const passed = o.check?.outcome === "approved" || o.check?.outcome === "would_approve";
  return (
    <>
      <section>
        <p><Link href="/payments">Payments</Link></p>
        <div className="head"><h1 className="num">{money(o.amount_minor)}, order {o.reference}</h1><StatusTag status={o.status} /></div>
        <p><Link href={`/students/${o.user_id}`}>{o.name ?? o.email ?? "Student"}</Link>{o.phone && <span className="num">, {o.phone}</span>}{o.has_access && o.status !== "approved" && ". This student already has access."}</p>
      </section>

      {o.submitted_at && (
        <section>
          <h2>Does the money match?</h2>
          <p className={`verdict ${passed ? "good" : ""}`}>{checkSummary(o.check)}</p>
          <table className="compare num">
            <thead><tr><th></th><th>Should be</th><th>Student says</th><th>Bank&apos;s receipt</th></tr></thead>
            <tbody>
              {compare(o, settings.methods.find((m) => m.id === o.method) ?? null).map((r) => (
                <tr key={r.label} className={r.ok === false ? "off" : ""}>
                  <td>{r.label}</td><td data-label="Should be">{r.expected}</td><td data-label="Student">{r.student}</td><td data-label="Bank">{r.bank}{r.ok === false && <span className="tag bad"> Does not match</span>}</td>
                </tr>
              ))}
            </tbody>
          </table>
          {o.same_transfer.length > 0 && (
            <p className="verdict">The same transfer is on {o.same_transfer.map((s, i) => <span key={s.id}>{i > 0 && ", "}<Link href={`/payments/${s.id}`}>{s.reference}</Link> ({STATUS[s.status].toLowerCase()}, {s.same_student ? "same student" : "another student"})</span>)}.</p>
          )}
        </section>
      )}

      {isWaiting(o) && (
        <section className="choices">
          <div>
            <h2>Approve</h2>
            <p>Find the transfer in your own {o.method === "cbe" ? "CBE" : "Telebirr"} account first. A screenshot or message from the student is not proof.</p>
            <ActionForm action={approve} button="Approve and unlock" busy="Approving">
              <input type="hidden" name="id" value={o.id} />
              <label>Amount you saw arrive, in birr<input name="amount" inputMode="decimal" autoComplete="off" required /></label>
              {needsBankNumber(o) && <label>Transfer number in your CBE statement <span className="hint">Starts with FT. The student gave a receipt link, which does not show it.</span><input name="bank" autoComplete="off" maxLength={20} required /></label>}
              <label>Note for yourself <span className="hint">Optional. The student does not see it in the app.</span><input name="note" maxLength={1000} /></label>
              <label className="tick"><input type="checkbox" name="confirm" value="yes" required />I found this transfer in the account.</label>
            </ActionForm>
          </div>
          <div>
            <h2>Reject</h2>
            <p>Use this when the transfer is not there or is not enough.</p>
            <ActionForm action={reject} button="Reject" busy="Rejecting" tone="danger">
              <input type="hidden" name="id" value={o.id} />
              <label>Reason <span className="hint">The student reads this.</span><textarea name="reason" maxLength={500} required /></label>
            </ActionForm>
          </div>
        </section>
      )}

      {o.status === "approved" && (
        <section>
          <h2>Refund</h2>
          <p>Send the money back yourself first. This records it and removes the student&apos;s access.</p>
          <details className="more">
            <summary>Record a refund</summary>
            <ActionForm action={refund} button="Record refund and remove access" tone="danger">
              <input type="hidden" name="id" value={o.id} />
              <label>Reason<textarea name="reason" maxLength={500} required /></label>
              <label className="tick"><input type="checkbox" name="confirm" value="yes" required />The money went back to the student.</label>
            </ActionForm>
          </details>
        </section>
      )}

      <section>
        <h2>What happened</h2>
        <dl className="facts num">
          {o.history.map((h, i) => <HistoryRow key={i} entry={h} />)}
        </dl>
        {o.rejection_reason && <p>Reason given to the student: {o.rejection_reason}</p>}
        {o.revoke_reason && <p>Reason for the refund: {o.revoke_reason}</p>}
        {o.admin_note && <p>Your note: {o.admin_note}</p>}
        {o.other_orders.length > 0 && <p>Other orders by this student: {o.other_orders.map((x, i) => <span key={x.id}>{i > 0 && ", "}<Link href={`/payments/${x.id}`}>{x.reference}</Link> ({STATUS[x.status].toLowerCase()})</span>)}</p>}
      </section>
    </>
  );
}

function HistoryRow({ entry }: { entry: LogEntry }) {
  return <><dt>{when(entry.at)}</dt><dd>{historyText(entry)}{entry.actor && <span className="soft">, by {entry.actor}</span>}</dd></>;
}
