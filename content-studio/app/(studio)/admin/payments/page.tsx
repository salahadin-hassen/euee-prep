import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { formatMinor, reviewFlags } from "@/lib/payment-review";
import { approvePayment, rejectPayment, revokePayment, savePaymentMethod, savePrice, startReview } from "./actions";

export const dynamic = "force-dynamic";

interface QueueRow {
  id: string;
  reference: string;
  status: string;
  user_id: string;
  email: string | null;
  phone: string | null;
  amount_minor: number;
  currency: string;
  payment_method: string | null;
  transaction_reference: string | null;
  declared_amount_minor: number | null;
  paid_at: string | null;
  payer_name: string | null;
  submitted_at: string | null;
  decided_at: string | null;
  rejection_reason: string | null;
  admin_note: string | null;
  revoked_at: string | null;
  revoke_reason: string | null;
  created_at: string;
  student_has_entitlement: boolean;
  student_other_orders: number;
}

interface AuditRow {
  entity_key: string;
  action: string;
  actor_id: string | null;
  at: string;
}

const VIEWS: Record<string, { label: string; statuses: string[] }> = {
  queue: { label: "To check", statuses: ["submitted", "under_review"] },
  approved: { label: "Approved", statuses: ["approved"] },
  closed: { label: "Rejected and revoked", statuses: ["rejected", "revoked"] },
  waiting: { label: "Not paid yet", statuses: ["awaiting_payment"] },
};

const when = (iso: string | null) => (iso ? new Date(iso).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short" }) : "—");

export default async function PaymentsPage({
  searchParams,
}: {
  searchParams: Promise<{ view?: string; ok?: string; error?: string }>;
}) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  const params = await searchParams;
  const view = params.view && (params.view in VIEWS || params.view === "settings") ? params.view : "queue";

  return (
    <main className="content">
      <h1>Payments</h1>
      <p className="lede">
        Check each transfer in the Telebirr or CBE account statement before approving. Approving gives the student
        every paper for good.
      </p>
      <nav className="flex-wrap" aria-label="Payment views" style={{ gap: 12, marginBottom: 24 }}>
        {[...Object.entries(VIEWS).map(([id, v]) => [id, v.label]), ["settings", "Price and accounts"]].map(([id, label]) => (
          <Link key={id} href={`/admin/payments?view=${id}`} aria-current={view === id ? "page" : undefined}
            className={view === id ? "button" : "back-link"}>
            {label}
          </Link>
        ))}
      </nav>
      {params.ok && <p className="success" role="status">{params.ok}</p>}
      {params.error && <p className="error" role="alert">{params.error}</p>}
      {view === "settings" ? <Settings /> : <Orders view={view} />}
    </main>
  );
}

async function Orders({ view }: { view: string }) {
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("payment_review_list", { p_statuses: VIEWS[view].statuses });
  if (error) return <p className="error">Could not load payments: {error.message}</p>;
  const rows = (data ?? []) as QueueRow[];
  if (rows.length === 0) return <p className="empty">Nothing here.</p>;

  const { data: auditData } = await supabase
    .from("content_audit_log")
    .select("entity_key, action, actor_id, at")
    .eq("entity", "purchase_orders")
    .in("entity_key", rows.map((r) => r.reference))
    .order("at", { ascending: true });
  const history = new Map<string, AuditRow[]>();
  for (const a of (auditData ?? []) as AuditRow[]) {
    history.set(a.entity_key, [...(history.get(a.entity_key) ?? []), a]);
  }

  return (
    <div className="grid" style={{ gap: 16 }}>
      {rows.map((o) => {
        const flags = reviewFlags(o);
        return (
          <section key={o.id} className="panel" aria-labelledby={`order-${o.id}`}>
            <div className="panel-head">
              <h2 id={`order-${o.id}`} style={{ fontFamily: "monospace" }}>{o.reference}</h2>
              <span className="badge">{o.status.replace("_", " ")}</span>
            </div>
            <dl className="paper-meta" style={{ display: "grid", gridTemplateColumns: "max-content 1fr", gap: "4px 16px" }}>
              <dt>Student</dt><dd>{o.email ?? "—"}{o.phone ? `, ${o.phone}` : ""}</dd>
              <dt>Price</dt><dd>{formatMinor(o.amount_minor)} {o.currency}</dd>
              <dt>Paid with</dt><dd>{o.payment_method ?? "—"}</dd>
              <dt>Transaction</dt><dd style={{ fontFamily: "monospace" }}>{o.transaction_reference ?? "—"}</dd>
              <dt>Declared amount</dt><dd>{formatMinor(o.declared_amount_minor)} {o.currency}</dd>
              <dt>Sent</dt><dd>{when(o.paid_at)}</dd>
              <dt>Sender name</dt><dd>{o.payer_name ?? "—"}</dd>
              <dt>Reported</dt><dd>{when(o.submitted_at)}</dd>
              {o.decided_at && (<><dt>Decided</dt><dd>{when(o.decided_at)}</dd></>)}
              {o.rejection_reason && (<><dt>Reason given</dt><dd>{o.rejection_reason}</dd></>)}
              {o.admin_note && (<><dt>Internal note</dt><dd>{o.admin_note}</dd></>)}
              {o.revoke_reason && (<><dt>Revoked because</dt><dd>{o.revoke_reason}</dd></>)}
              <dt>Other orders</dt><dd>{o.student_other_orders}</dd>
            </dl>
            {flags.length > 0 && (
              <ul className="flag-note">{flags.map((f) => <li key={f}>{f}</li>)}</ul>
            )}

            {o.status === "submitted" && (
              <form action={startReview}>
                <input type="hidden" name="order_id" value={o.id} />
                <button className="button button--assign" type="submit">I am checking this</button>
              </form>
            )}

            {(o.status === "submitted" || o.status === "under_review") && (
              <div className="grid" style={{ gridTemplateColumns: "1fr 1fr", gap: 16, marginTop: 12 }}>
                <form action={approvePayment} className="form">
                  <input type="hidden" name="order_id" value={o.id} />
                  <label>
                    Amount that arrived ({o.currency})
                    <input name="verified_amount" inputMode="decimal" required autoComplete="off" />
                  </label>
                  <label>
                    Internal note (optional)
                    <input name="note" maxLength={1000} />
                  </label>
                  <label className="radio-label">
                    <input type="checkbox" name="confirm" value="yes" required />
                    I found this transfer in the account records
                  </label>
                  <button className="button" type="submit">Approve and unlock</button>
                </form>
                <form action={rejectPayment} className="form">
                  <input type="hidden" name="order_id" value={o.id} />
                  <label>
                    Reason, shown to the student
                    <input name="reason" required minLength={3} maxLength={300} />
                  </label>
                  <label>
                    Internal note (optional)
                    <input name="note" maxLength={1000} />
                  </label>
                  <button className="button button--revoke" type="submit">Reject</button>
                </form>
              </div>
            )}

            {o.status === "approved" && (
              <details style={{ marginTop: 12 }}>
                <summary>Revoke access (confirmed refund, chargeback or fraud)</summary>
                <form action={revokePayment} className="form">
                  <input type="hidden" name="order_id" value={o.id} />
                  <label>
                    Why
                    <input name="reason" required minLength={3} maxLength={300} />
                  </label>
                  <label className="radio-label">
                    <input type="checkbox" name="confirm" value="yes" required />
                    Revoke this student&apos;s access to paid papers
                  </label>
                  <button className="button button--revoke" type="submit">Revoke access</button>
                </form>
              </details>
            )}

            <details style={{ marginTop: 12 }}>
              <summary>History</summary>
              <ol>
                {(history.get(o.reference) ?? []).map((h, i) => (
                  <li key={i}>{when(h.at)}: {h.action.replace("purchase_order.", "")}{h.actor_id ? ` by ${h.actor_id === o.user_id ? "student" : "staff " + h.actor_id.slice(0, 8)}` : ""}</li>
                ))}
              </ol>
            </details>
          </section>
        );
      })}
    </div>
  );
}

async function Settings() {
  const supabase = await createClient();
  const [{ data: product }, { data: methods }] = await Promise.all([
    supabase.from("products").select("price_minor, currency").eq("id", "all_papers_lifetime").maybeSingle(),
    supabase.from("payment_methods").select("id, display_name, account_name, account_number, instructions, enabled").order("sort_order"),
  ]);
  return (
    <div className="grid" style={{ gap: 16 }}>
      <section className="panel">
        <h2>Price</h2>
        <p className="lede">One payment unlocks every paper for good. Changing the price affects only new orders.</p>
        <form action={savePrice} className="form">
          <label>
            Price
            <input name="price" inputMode="decimal" required defaultValue={product?.price_minor ? formatMinor(product.price_minor) : ""} />
          </label>
          <label>
            Currency (three letters, e.g. ETB)
            <input name="currency" required maxLength={3} defaultValue={product?.currency ?? ""} />
          </label>
          <button className="button" type="submit">Save price</button>
        </form>
      </section>
      {(methods ?? []).map((m) => (
        <section key={m.id} className="panel">
          <h2>{m.display_name}</h2>
          <form action={savePaymentMethod} className="form">
            <input type="hidden" name="method_id" value={m.id} />
            <label>
              Account name
              <input name="account_name" maxLength={120} defaultValue={m.account_name ?? ""} />
            </label>
            <label>
              Account or phone number
              <input name="account_number" maxLength={40} defaultValue={m.account_number ?? ""} />
            </label>
            <label>
              Extra instructions for students (optional)
              <textarea name="instructions" maxLength={600} defaultValue={m.instructions ?? ""} />
            </label>
            <label className="radio-label">
              <input type="checkbox" name="enabled" value="yes" defaultChecked={m.enabled} />
              Show this method to students
            </label>
            <button className="button" type="submit">Save {m.display_name}</button>
          </form>
        </section>
      ))}
      <p className="sidebar-note">
        Students can buy only when a price is set and at least one method is on. Every change here is recorded in the
        audit log.
      </p>
    </div>
  );
}
