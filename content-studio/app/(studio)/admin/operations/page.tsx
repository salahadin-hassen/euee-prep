import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { attentionItems, type OperationsStatus, type Urgency } from "@/lib/operations";
import { paperAccessMode } from "@/lib/access-control";

export const dynamic = "force-dynamic";

/*
 * What needs doing, from public.operations_status() (OPS-1). Read-only:
 * counts and ages, never names, emails, phones or references.
 */

const URGENCY_LABEL: Record<Urgency, string> = { now: "Act now", today: "Today", check: "Check" };

export default async function OperationsPage() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  const { data, error } = await supabase.rpc("operations_status");
  if (error || !data) {
    return (
      <main className="content">
        <h1>Operations</h1>
        <p className="error" role="alert">
          The status could not be loaded. If this persists, the database may be unavailable: check the Supabase
          status page and the project&apos;s logs.
        </p>
      </main>
    );
  }
  const s = data as OperationsStatus;
  const mode = paperAccessMode();
  const items = attentionItems(s, mode);
  const reasons = Object.entries(s.downloads_24h.refused_by_reason).sort((a, b) => b[1] - a[1]);

  return (
    <main className="content">
      <h1>Operations</h1>
      <p className="lede">What needs doing, worked out from the studio&apos;s own records when this page loaded.</p>

      {items.length === 0 ? (
        <p className="success" role="status">Nothing needs attention.</p>
      ) : (
        <div className="grid" style={{ gap: 12, marginBottom: 32 }}>
          {items.map((item) => (
            <section key={item.title} className={item.urgency === "now" ? "panel panel--flagged" : "panel"}>
              <div className="panel-head">
                <h2 style={{ margin: 0, fontSize: "1rem" }}>{item.title}</h2>
                <span className="badge">{URGENCY_LABEL[item.urgency]}</span>
              </div>
              <p style={{ margin: "8px 0 0" }}>
                {item.action} {item.href && <Link href={item.href}>Open</Link>}
              </p>
            </section>
          ))}
        </div>
      )}

      <h2>Last 24 hours and 7 days</h2>
      <div className="qa-stats">
        <Stat label="Payments to check" value={s.payments.waiting} />
        <Stat label="Oldest waiting (hours)" value={s.payments.oldest_waiting_hours ?? "–"} />
        <Stat label="Approved, 7 days" value={s.payments.approved_7d} />
        <Stat label="Rejected, 7 days" value={s.payments.rejected_7d} />
        <Stat label="Downloads, 24 h" value={s.downloads_24h.allowed} />
        <Stat label="Refused downloads, 24 h" value={s.downloads_24h.refused} />
        <Stat label="Published papers" value={s.content.published_papers} />
        <Stat label={mode === "tiered" ? "Free papers" : "Free papers (all open now)"} value={s.content.trial_papers} />
        <Stat label="Content changes to review" value={s.content.pending_source_changes} />
        <Stat label="Stuck extraction jobs" value={s.extraction.stuck} />
        <Stat label="Role changes, 7 days" value={s.security_7d.role_changes} />
      </div>
      {reasons.length > 0 && (
        <>
          <h2>Why downloads were refused (24 h)</h2>
          <ul>{reasons.map(([reason, n]) => <li key={reason}>{reason}: {n}</li>)}</ul>
        </>
      )}
    </main>
  );
}

function Stat({ label, value }: { label: string; value: number | string }) {
  return (
    <div className="qa-stat">
      <span className="qa-stat-value">{value}</span>
      <span className="qa-stat-label">{label}</span>
    </div>
  );
}
