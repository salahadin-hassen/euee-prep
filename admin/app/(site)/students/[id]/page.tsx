import Link from "next/link";
import { notFound } from "next/navigation";
import { setAccess } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { StatusTag } from "@/components/status";
import { ago, money, when } from "@/lib/format";
import type { Order } from "@/lib/payments";
import { call } from "@/lib/supabase";

export const metadata = { title: "Student" };

interface Student {
  user_id: string; email: string; phone: string; created_at: string; last_sign_in_at: string | null;
  access: { status: "active" | "revoked"; granted_at: string; source_order_id: string | null; grant_reason: string | null; granted_by: string | null; revoked_at: string | null; revoke_reason: string | null } | null;
  orders: Order[];
}

export default async function StudentPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/.test(id)) notFound();
  const s = await call<Student | null>("admin_student", { p_user_id: id });
  if (!s) notFound();
  const a = s.access;
  const active = a?.status === "active";
  const paid = s.orders.some((o) => o.status === "approved");
  return (
    <>
      <section>
        <p><Link href="/students">Students</Link></p>
        <h1 className="clip">{s.email}</h1>
      </section>
      <section>
        <dl className="facts num">
          <dt>Phone</dt><dd><a href={`tel:${s.phone}`}>{s.phone}</a></dd>
          <dt>Joined</dt><dd>{when(s.created_at)}</dd>
          <dt>Last signed in</dt><dd>{ago(s.last_sign_in_at)}</dd>
          <dt>Access</dt>
          <dd>
            {active && a.source_order_id && `Everything, since ${when(a.granted_at)}.`}
            {active && !a.source_order_id && `Everything, given free on ${when(a.granted_at)}${a.granted_by ? ` by ${a.granted_by}` : ""}: ${a.grant_reason}`}
            {!active && !a && "Free papers only."}
            {!active && a && `Free papers only. Access ended ${when(a.revoked_at)}: ${a.revoke_reason}`}
          </dd>
        </dl>
      </section>
      <section>
        <h2>Payments</h2>
        {s.orders.length === 0 ? <p className="soft">None.</p> : (
          <table className="list">
            <thead><tr><th>Order</th><th>Amount</th><th>Date</th><th>Status</th></tr></thead>
            <tbody>
              {s.orders.map((o) => (
                <tr key={o.id} className="link">
                  <td className="main"><Link className="cover num" href={`/payments/${o.id}`}>{o.reference}</Link></td>
                  <td className="num desk">{money(o.amount_minor)}</td><td className="num sub"><span className="phone">{money(o.amount_minor)}, </span>{when(o.submitted_at ?? o.created_at)}</td><td className="end"><StatusTag status={o.status} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </section>
      <section>
        <h2>{active ? "Remove access" : "Give access for free"}</h2>
        {active && paid ? <p>This student paid, so access ends only with a refund. Open the approved payment above.</p> : (
          <>
            <p>{active ? "Papers already on the phone stay there." : "For a tester, a prize, or someone you want to help. It is not counted as a sale."}</p>
            <ActionForm action={setAccess} button={active ? "Remove access" : "Give access"} tone={active ? "danger" : ""}>
              <input type="hidden" name="id" value={s.user_id} />
              <input type="hidden" name="give" value={active ? "no" : "yes"} />
              <label>Reason<input name="reason" maxLength={300} required autoComplete="off" /></label>
            </ActionForm>
          </>
        )}
      </section>
    </>
  );
}
