/**
 * The operations status (public.operations_status(), OPS-1) as a short list
 * of things to act on, most urgent first. Thresholds follow
 * docs/operations-checklist.md: a payment answered within a working day, a
 * dead extraction worker noticed the same day, and every role, price and
 * payment-account change recognised by the founder.
 */

export interface OperationsStatus {
  generated_at: string;
  payments: { waiting: number; waiting_over_24h: number; oldest_waiting_hours: number | null; approved_7d: number; rejected_7d: number; revoked_7d: number };
  content: { pending_source_changes: number; oldest_pending_change_days: number | null; import_runs_7d: Record<string, number>; published_papers: number; trial_papers: number; last_published_at: string | null };
  extraction: { stuck: number; failed_7d: number };
  downloads_24h: { allowed: number; refused: number; refused_by_reason: Record<string, number> };
  security_7d: { role_changes: number; price_changes: number; payment_account_changes: number; revocations: number };
  accounts: { pending_staff_accounts: number };
}

export type Urgency = "now" | "today" | "check";

export interface AttentionItem {
  urgency: Urgency;
  title: string;
  action: string;
  href?: string;
}

/** Published papers the production catalog is expected to hold (52 on 22 Dec 2026). */
export const EXPECTED_MINIMUM_PAPERS = 52;
/** Refused downloads in a day above which someone may be scraping or the app is misbehaving. */
export const REFUSED_DOWNLOADS_ALERT = 200;

const plural = (n: number, one: string, many = `${one}s`) => `${n} ${n === 1 ? one : many}`;

export function attentionItems(s: OperationsStatus, accessMode: "open" | "tiered" = "open"): AttentionItem[] {
  const items: AttentionItem[] = [];
  // An unlisted paper counts as paid, so tiered mode with no trial rows locks
  // every paper, the free ones included (found by the upgrade rehearsal).
  if (accessMode === "tiered" && s.content.trial_papers === 0) {
    items.push({
      urgency: "now",
      title: "Paid access is on, but no paper is marked free",
      action: "Every paper needs the unlock, including the trial papers. Apply the approved trial list (supabase/seed/trial_papers.sql), or unset PAPER_ACCESS_MODE until it is approved.",
    });
  }
  if (s.content.published_papers < EXPECTED_MINIMUM_PAPERS) {
    items.push({
      urgency: "now",
      title: `The catalog lists ${s.content.published_papers} papers, fewer than ${EXPECTED_MINIMUM_PAPERS}`,
      action: "Students may be missing papers. Check the published-papers table and storage before anything else.",
    });
  }
  if (s.payments.waiting_over_24h > 0) {
    items.push({
      urgency: "now",
      title: `${plural(s.payments.waiting_over_24h, "payment")} waiting more than a day`,
      action: "Find each transfer in the Telebirr or CBE statement, then approve or reject it with a reason.",
      href: "/admin/payments",
    });
  } else if (s.payments.waiting > 0) {
    items.push({
      urgency: "today",
      title: `${plural(s.payments.waiting, "payment")} to check`,
      action: "Check them against the statement today.",
      href: "/admin/payments",
    });
  }
  if (s.extraction.stuck > 0) {
    items.push({
      urgency: "today",
      title: `${plural(s.extraction.stuck, "extraction job")} whose worker stopped`,
      action: "The next worker run reclaims them. If it doesn't, check the worker's GitHub Actions log.",
    });
  }
  if (s.downloads_24h.refused >= REFUSED_DOWNLOADS_ALERT) {
    items.push({
      urgency: "today",
      title: `${s.downloads_24h.refused} downloads refused in a day`,
      action: "Look at the reasons below. Many rate-limit refusals from few installs can mean scraping; many signature refusals can mean an app build problem.",
    });
  }
  const sec = s.security_7d;
  const securityChanges = sec.role_changes + sec.price_changes + sec.payment_account_changes;
  if (securityChanges > 0) {
    items.push({
      urgency: "check",
      title: `${plural(securityChanges, "role, price or payment-account change")} this week`,
      action: "Each should be a change you made or know about. If not, follow 'Studio account taken over' in the operations checklist.",
    });
  }
  if (sec.revocations > 0) {
    items.push({ urgency: "check", title: `${plural(sec.revocations, "unlock")} revoked this week`, action: "Each should match a confirmed refund or a wrong approval." });
  }
  if (s.content.pending_source_changes > 0) {
    items.push({
      urgency: "check",
      title: `${plural(s.content.pending_source_changes, "content change")} from the repository waiting for review`,
      action: "Accept or reject them on each paper's page. A paper with pending changes cannot be published.",
      href: "/admin/content-source",
    });
  }
  if (s.accounts.pending_staff_accounts > 0) {
    items.push({
      urgency: "check",
      title: `${plural(s.accounts.pending_staff_accounts, "account")} waiting for a studio role`,
      action: "Give a role only to people you know. Delete accounts you don't recognise.",
      href: "/admin/reviewers",
    });
  }
  const order: Record<Urgency, number> = { now: 0, today: 1, check: 2 };
  return items.sort((a, b) => order[a.urgency] - order[b.urgency]);
}
