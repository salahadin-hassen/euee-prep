/** The audit log in plain words. */
import { money } from "./format.ts";

export interface LogEntry {
  id: number;
  at: string;
  action: string;
  entity_key: string | null;
  actor: string | null;
  before: Record<string, unknown> | null;
  after: Record<string, unknown> | null;
}

const PLAIN: Record<string, string> = {
  "purchase_order.awaiting_payment": "Order made",
  "purchase_order.submitted": "Student reported the payment",
  "purchase_order.under_review": "An admin started checking it",
  "purchase_order.approved": "Payment approved",
  "purchase_order.rejected": "Payment rejected",
  "purchase_order.cancelled": "Order cancelled by the student",
  "purchase_order.revoked": "Payment refunded, access removed",
  "payment_check.approved": "Bank's receipt passed every rule",
  "payment_check.would_approve": "Bank's receipt passed every rule (trial)",
  "payment_check.needs_review": "Automatic check left it to an admin",
  "entitlement.granted": "Everything unlocked for a student",
  "access.given_free": "Access given for free",
  "student.phone_released": "Account released from its phone",
  "student.password_reset": "Student's password reset",
  "student.number_changed": "Student's number changed",
  "student.number_freed": "Phone number freed for its owner",
  "content.hidden": "Hidden from the app",
  "content.shown": "Shown in the app again",
  "published_paper.insert": "Paper published",
  "published_paper.update": "Published paper changed",
  "published_paper.delete": "Published paper deleted",
  "note_pack.insert": "Notes published",
  "note_pack.delete": "Notes withdrawn",
  "payment_checker_settings.update": "Automatic check settings changed",
  "profile.created": "Staff account made",
  "profile.deleted": "Staff account deleted",
};

export function historyText({ action, before, after }: LogEntry): string {
  const changed = (key: string) => before?.[key] !== after?.[key];
  if (action === "products.update") {
    return changed("price_minor") ? `Price changed from ${before?.price_minor ? money(Number(before.price_minor)) : "none"} to ${money(Number(after?.price_minor))}` : "Product changed";
  }
  if (action === "payment_methods.update") {
    const what = [changed("account_number") && "number", changed("account_name") && "name", changed("instructions") && "instructions",
      changed("enabled") && (after?.enabled ? "switched on" : "switched off")].filter(Boolean);
    return `Payment account changed${what.length ? `: ${what.join(", ")}` : ""}`;
  }
  if (action.startsWith("paper_tier.")) return after?.tier === "trial" ? "Paper made free" : "Paper made paid";
  if (action === "entitlement.changed") return after?.status === "active" ? "Everything unlocked for a student" : "Access removed from a student";
  if (action === "profile.role_changed") return `Staff role changed from ${String(before?.role)} to ${String(after?.role)}`;
  const text = PLAIN[action] ?? action.replaceAll(/[._]/g, " ");
  return typeof after?.reason === "string" && (action.startsWith("content.") || action.startsWith("access.")) ? `${text}: ${after.reason}` : text;
}
